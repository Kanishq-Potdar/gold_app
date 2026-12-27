import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { test } from "node:test";
import { createIngestionHandler } from "./handler.ts";

const token = "a".repeat(64);
const observedAt = "2026-12-24T12:00:00.000Z";
const checkedAt = "2026-12-24T12:08:00.000Z";
const metadata = { status: "success", currency: "INR", unit: "toz", timestamps: { metal: observedAt } };
const quotes = {
  ibja_gold: 311035,
  ibja_silver: 3110.35,
  platinum: 124414,
  gold: 300000,
  silver: 3000,
  mcx_gold: 320000,
};

type Call = { url: URL; options?: RequestInit };

function setup(upstream: Response | Error, database = new Response(null, { status: 204 }), overrides = {}, decision = "reserved") {
  const calls: Call[] = [];
  const reservations: Call[] = [];
  const values: Record<string, string | undefined> = {
    PRICE_INGEST_TOKEN: token,
    METALS_DEV_API_KEY: "fixture-provider-key",
    SUPABASE_URL: "https://fixture.supabase.co",
    SUPABASE_SECRET_KEYS: '{"default":"sb_secret_fixture"}',
    ...overrides,
  };
  const fetcher: typeof fetch = async (input, options) => {
    const url = new URL(String(input));
    if (url.pathname.endsWith("/reserve_price_sync_attempt")) {
      reservations.push({ url, options });
      return Response.json(decision);
    }
    calls.push({ url, options });
    if (calls.length > 1) return database;
    if (upstream instanceof Error) throw upstream;
    return upstream;
  };
  const handle = createIngestionHandler((name) => values[name], fetcher, () => new Date(checkedAt));
  const request = (headers: HeadersInit = { Authorization: `Bearer ${token}` }, method = "POST") =>
    handle(new Request("https://fixture.supabase.co/functions/v1/sync-metal-prices", { method, headers }));
  return { request, calls, reservations };
}

test("checks POST and the dedicated token before making network calls", async () => {
  const { request, calls, reservations } = setup(Response.json({ ...metadata, metals: quotes }));
  const badMethod = await request({}, "GET");
  assert.equal(badMethod.status, 405);
  assert.equal(badMethod.headers.get("allow"), "POST");
  for (const headers of [
    {},
    { apikey: "sb_publishable_fixture" },
    { Authorization: "Bearer fixture-user-jwt" },
    { Authorization: `Bearer ${"b".repeat(64)}` },
  ]) {
    assert.equal((await request(headers as HeadersInit)).status, 401);
  }
  assert.equal(calls.length, 0);
  assert.equal(reservations.length, 0);
});

test("fails closed without valid server credentials", async () => {
  for (const overrides of [
    { PRICE_INGEST_TOKEN: undefined },
    { PRICE_INGEST_TOKEN: "too-short" },
    { METALS_DEV_API_KEY: undefined },
    { SUPABASE_URL: undefined },
    { SUPABASE_SECRET_KEYS: '{"default":"sb_publishable_fixture"}' },
  ]) {
    const { request, calls } = setup(Response.json({ ...metadata, metals: quotes }), undefined, overrides);
    assert.equal((await request()).status, 503);
    assert.equal(calls.length, 0);
  }
});

test("requests INR/toz once and writes one normalized batch with no fixing timestamps", async () => {
  const { request, calls } = setup(Response.json({ ...metadata, metals: quotes }));
  const result = await request();
  assert.equal(result.status, 200);
  assert.deepEqual(await result.json(), { status: "ok", last_checked_at: checkedAt, metals: 3 });
  assert.equal(calls.length, 2);
  assert.equal(calls[0].url.origin, "https://api.metals.dev");
  assert.equal(calls[0].url.pathname, "/v1/latest");
  assert.equal(calls[0].url.searchParams.get("currency"), "INR");
  assert.equal(calls[0].url.searchParams.get("unit"), "toz");
  assert.equal(calls[0].url.searchParams.has("api_key"), true);
  assert.equal(calls[0].options?.redirect, "error");
  assert.equal(calls[1].url.pathname, "/rest/v1/rpc/write_metal_price_batch");
  assert.equal(calls[1].options?.method, "POST");
  assert.equal(new Headers(calls[1].options?.headers).get("apikey"), "sb_secret_fixture");
  assert.deepEqual(JSON.parse(String(calls[1].options?.body)), {
    p_observed_at: observedAt,
    p_fetched_at: checkedAt,
    p_rates: [
      { metal: "gold", source: "ibja", fineness: 999, price_inr_per_gram: 10000, source_updated_at: null },
      { metal: "silver", source: "ibja", fineness: 999, price_inr_per_gram: 100, source_updated_at: null },
      { metal: "platinum", source: "spot", fineness: null, price_inr_per_gram: 4000, source_updated_at: null },
    ],
  });
});

test("does not substitute spot if IBJA is absent or unusable", async () => {
  for (const metals of [
    { ...quotes, ibja_gold: undefined },
    { ...quotes, ibja_silver: null },
    { ...quotes, ibja_silver: "3110.35" },
    { ...quotes, ibja_gold: -1 },
    { ...quotes, platinum: 0 },
  ]) {
    const { request, calls } = setup(Response.json({ ...metadata, metals }));
    assert.equal((await request()).status, 502);
    assert.equal(calls.length, 1);
  }
});

test("rejects wrong currency or units, bad timestamps and unsuccessful provider status", async () => {
  for (const invalid of [
    { currency: "USD" },
    { unit: "oz" },
    { timestamps: { metal: "2026-02-30T00:00:00Z" } },
    { timestamps: { metal: "2026-12-24T12:00:00" } },
    { timestamps: {} },
    { status: "failure", error_message: "fixture-provider-key" },
  ]) {
    const { request, calls } = setup(Response.json({ ...metadata, metals: quotes, ...invalid }));
    const result = await request();
    assert.equal(result.status, 502);
    assert.deepEqual(await result.json(), { code: "invalid_provider_response" });
    assert.equal(calls.length, 1);
  }
});

test("accepts a gram response without converting it again and supports the legacy RPC credential", async () => {
  const { request, calls } = setup(
    Response.json({ ...metadata, timestamps: undefined, timestamp: observedAt, unit: "g", metals: quotes }),
    undefined,
    { SUPABASE_SECRET_KEYS: undefined, SUPABASE_SERVICE_ROLE_KEY: "fixture-service-role" },
  );
  assert.equal((await request()).status, 200);
  assert.equal(new Headers(calls[1].options?.headers).get("authorization"), "Bearer fixture-service-role");
  assert.equal(JSON.parse(String(calls[1].options?.body)).p_rates[0].price_inr_per_gram, quotes.ibja_gold);
});

test("returns safe errors and does not retry provider or database failures", async () => {
  for (const upstream of [
    new Response("fixture-provider-key", { status: 429 }),
    new Response("not JSON"),
    new Error("fixture-provider-key"),
  ]) {
    const { request, calls } = setup(upstream);
    const result = await request();
    assert.equal(result.status, 502);
    assert.equal((await result.text()).includes("fixture-provider-key"), false);
    assert.equal(calls.length, 1);
  }
  const { request, calls } = setup(
    Response.json({ ...metadata, metals: quotes }),
    new Response("sb_secret_fixture", { status: 500 }),
  );
  const result = await request();
  assert.equal(result.status, 502);
  assert.deepEqual(await result.json(), { code: "batch_write_failed" });
  assert.equal(calls.length, 2);
});

test("quota guard blocks provider calls at the limit or when the guard fails", async () => {
  for (const [decision, status] of [["quota_reached", 429], ["unexpected", 503]] as const) {
    const { request, calls, reservations } = setup(
      Response.json({ ...metadata, metals: quotes }), undefined, {}, decision,
    );
    assert.equal((await request()).status, status);
    assert.equal(reservations.length, 1);
    assert.equal(calls.length, 0);
  }
});

test("signed cron requests expire and reserve the signed nonce exactly once", async () => {
  const nonce = "1629f52d-180c-4565-9de3-47a05621e616";
  const time = Date.parse(checkedAt) / 1000;
  const signed = (issued: number) => ({
    "X-Price-Sync-Nonce": nonce,
    "X-Price-Sync-Time": String(issued),
    "X-Price-Sync-Signature": createHmac("sha256", token)
      .update(`sync-metal-prices:${issued}:${nonce}`).digest("hex"),
  });
  const allowed = setup(Response.json({ ...metadata, metals: quotes }));
  assert.equal((await allowed.request(signed(time - 121))).status, 401);
  assert.equal((await allowed.request({ ...signed(time), "X-Price-Sync-Signature": "b".repeat(64) })).status, 401);
  assert.equal(allowed.reservations.length, 0);
  assert.equal((await allowed.request(signed(time))).status, 200);
  assert.equal(allowed.reservations.length, 1);
  assert.deepEqual(JSON.parse(String(allowed.reservations[0].options?.body)), { p_attempt_id: nonce });

  const replay = setup(Response.json({ ...metadata, metals: quotes }), undefined, {}, "duplicate");
  assert.equal((await replay.request(signed(time))).status, 409);
  assert.equal(replay.calls.length, 0);
});
