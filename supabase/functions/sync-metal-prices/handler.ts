import { createHmac, timingSafeEqual } from "node:crypto";

const providerUrl = "https://api.metals.dev/v1/latest";
const gramsPerTroyOunce = 31.1035;
const tokenPattern = /^[a-f0-9]{64}$/;
const requestTimeoutMs = 12_000;
const encoder = new TextEncoder();

const series = [
  { metal: "gold", symbol: "ibja_gold", source: "ibja", fineness: 999 },
  { metal: "silver", symbol: "ibja_silver", source: "ibja", fineness: 999 },
  { metal: "platinum", symbol: "platinum", source: "spot", fineness: null },
] as const;

type Env = (name: string) => string | undefined;

function record(value: unknown): Record<string, unknown> | undefined {
  return typeof value === "object" && value !== null && !Array.isArray(value)
    ? value as Record<string, unknown>
    : undefined;
}

function parseTimestamp(value: unknown): string | undefined {
  if (
    typeof value !== "string" ||
    !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(value)
  ) return undefined;

  const calendarDate = new Date(value.slice(0, 10));
  const date = new Date(value);
  if (
    !Number.isFinite(calendarDate.getTime()) ||
    calendarDate.toISOString().slice(0, 10) !== value.slice(0, 10) ||
    !Number.isFinite(date.getTime())
  ) return undefined;
  return date.toISOString();
}

function normalizeResponse(value: unknown) {
  const payload = record(value);
  if (payload?.status !== "success" || payload.currency !== "INR") {
    return undefined;
  }
  const divisor = payload.unit === "toz" ? gramsPerTroyOunce
    : payload.unit === "g" ? 1
    : undefined;
  const metals = record(payload.metals);
  const observedAt = parseTimestamp(record(payload.timestamps)?.metal ?? payload.timestamp);
  if (divisor === undefined || !metals || !observedAt) return undefined;

  const rates = [];
  for (const { metal, symbol, source, fineness } of series) {
    const amount = metals[symbol];
    if (typeof amount !== "number" || !Number.isFinite(amount) || amount <= 0) {
      return undefined;
    }
    const price = amount / divisor;
    if (price <= 0) return undefined;
    rates.push({
      metal,
      source,
      fineness,
      price_inr_per_gram: price,
      source_updated_at: null,
    });
  }
  return { observedAt, rates };
}

function databaseHeaders(env: Env): Headers | undefined {
  const namedKeys = env("SUPABASE_SECRET_KEYS");
  if (namedKeys) {
    const key = record(JSON.parse(namedKeys))?.default;
    if (typeof key === "string" && key.startsWith("sb_secret_")) {
      return new Headers({ apikey: key, "Content-Type": "application/json" });
    }
  }
  const key = env("SUPABASE_SERVICE_ROLE_KEY");
  if (!key) return undefined;
  return new Headers({
    apikey: key,
    Authorization: `Bearer ${key}`,
    "Content-Type": "application/json",
  });
}

function reply(status: number, payload: object, headers?: HeadersInit) {
  const responseHeaders = new Headers(headers);
  responseHeaders.set("Cache-Control", "no-store");
  return Response.json(payload, { status, headers: responseHeaders });
}

function authenticate(headers: Headers, token: string, now: () => Date) {
  const incoming = headers.get("authorization")?.match(/^Bearer ([a-f0-9]{64})$/i)?.[1];
  if (incoming && timingSafeEqual(encoder.encode(incoming), encoder.encode(token))) {
    return crypto.randomUUID();
  }
  const time = headers.get("X-Price-Sync-Time");
  const nonce = headers.get("X-Price-Sync-Nonce");
  const signature = headers.get("X-Price-Sync-Signature");
  if (
    !time || !/^\d{10}$/.test(time) ||
    Math.abs(Math.floor(now().getTime() / 1000) - Number(time)) > 120 ||
    !nonce || !/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(nonce) ||
    !signature || !tokenPattern.test(signature)
  ) return undefined;
  const expected = createHmac("sha256", token)
    .update(`sync-metal-prices:${time}:${nonce}`).digest("hex");
  if (timingSafeEqual(encoder.encode(signature), encoder.encode(expected))) return nonce;
}

export function createIngestionHandler(
  env: Env,
  fetcher: typeof fetch = fetch,
  now: () => Date = () => new Date(),
) {
  return async (request: Request): Promise<Response> => {
    if (request.method !== "POST") {
      return reply(405, { code: "method_not_allowed" }, { Allow: "POST" });
    }
    const expectedToken = env("PRICE_INGEST_TOKEN");
    if (!expectedToken || !tokenPattern.test(expectedToken)) {
      return reply(503, { code: "ingestion_not_configured" });
    }
    const attemptId = authenticate(request.headers, expectedToken, now);
    if (!attemptId) {
      return reply(401, { code: "unauthorized" });
    }

    let rpcUrl: URL;
    let rpcHeaders: Headers | undefined;
    const providerKey = env("METALS_DEV_API_KEY");
    try {
      rpcUrl = new URL("/rest/v1/rpc/write_metal_price_batch", env("SUPABASE_URL"));
      rpcHeaders = databaseHeaders(env);
      if (!providerKey || !rpcHeaders || !["https:", "http:"].includes(rpcUrl.protocol)) {
        return reply(503, { code: "ingestion_not_configured" });
      }
    } catch {
      return reply(503, { code: "ingestion_not_configured" });
    }

    try {
      const reservation = await fetcher(new URL("reserve_price_sync_attempt", rpcUrl), {
        method: "POST",
        headers: rpcHeaders,
        redirect: "error",
        signal: AbortSignal.timeout(requestTimeoutMs),
        body: JSON.stringify({ p_attempt_id: attemptId }),
      });
      if (!reservation.ok) return reply(503, { code: "quota_guard_unavailable" });
      const decision = await reservation.json();
      if (decision === "quota_reached") return reply(429, { code: "monthly_quota_reached" });
      if (decision === "duplicate") return reply(409, { code: "duplicate_attempt" });
      if (decision !== "reserved") return reply(503, { code: "quota_guard_unavailable" });
    } catch {
      return reply(503, { code: "quota_guard_unavailable" });
    }

    const latest = new URL(providerUrl);
    latest.searchParams.set("currency", "INR");
    latest.searchParams.set("unit", "toz");
    latest.searchParams.set("api_key", providerKey);
    let payload: unknown;
    let checkedAt: string;
    try {
      const response = await fetcher(latest, {
        headers: { Accept: "application/json" },
        redirect: "error",
        signal: AbortSignal.timeout(requestTimeoutMs),
      });
      if (!response.ok) return reply(502, { code: "provider_http_error" });
      payload = await response.json();
      checkedAt = now().toISOString();
    } catch {
      return reply(502, { code: "provider_request_failed" });
    }

    const batch = normalizeResponse(payload);
    if (!batch) return reply(502, { code: "invalid_provider_response" });

    try {
      const result = await fetcher(rpcUrl, {
        method: "POST",
        headers: rpcHeaders,
        redirect: "error",
        signal: AbortSignal.timeout(requestTimeoutMs),
        body: JSON.stringify({
          p_observed_at: batch.observedAt,
          p_fetched_at: checkedAt,
          p_rates: batch.rates,
        }),
      });
      if (!result.ok) return reply(502, { code: "batch_write_failed" });
    } catch {
      return reply(502, { code: "batch_write_failed" });
    }

    return reply(200, { status: "ok", last_checked_at: checkedAt, metals: 3 });
  };
}
