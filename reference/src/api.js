/**
 * api.js — Central fetch wrapper.
 * - Logs every call to the global log store via a callback.
 * - Supports a simulateOffline flag that short-circuits all requests.
 * - Caches last successful response per endpoint for offline fallback.
 */

/** Module-level flags mutated by the Offline Simulator section. */
export const apiState = {
  simulateOffline: false,
};

/** In-memory cache of last successful response per URL. */
const responseCache = new Map();

/**
 * @param {string} url            Full URL to fetch
 * @param {object} opts           fetch() options
 * @param {function} logEntry     Callback(logEntry) from useLog()
 * @param {boolean} noCache       If true, adds Cache-Control: no-store header
 * @returns {{ ok, data, status, headers, cached, error }}
 */
export async function apiFetch(url, { logEntry, noCache = false, ...fetchOpts } = {}) {
  const startedAt = new Date().toISOString();
  const method = fetchOpts.method ?? 'GET';

  if (apiState.simulateOffline) {
    const cached = responseCache.get(url);
    const entry = {
      ts: startedAt,
      method,
      url,
      status: 0,
      ok: false,
      error: 'SIMULATED_OFFLINE',
      cached: cached ?? null,
      headers: {},
    };
    logEntry?.(entry);
    return { ok: false, error: 'SIMULATED_OFFLINE', cached: cached ?? null, status: 0, headers: {} };
  }

  const headers = {
    'Content-Type': 'application/json',
    ...(noCache ? { 'Cache-Control': 'no-store, no-cache', Pragma: 'no-cache' } : {}),
    ...(fetchOpts.headers ?? {}),
  };

  let status = 0;
  let responseHeaders = {};
  let data = null;
  let error = null;

  try {
    const res = await fetch(url, { ...fetchOpts, headers });
    status = res.status;

    // Capture interesting headers
    responseHeaders = {};
    for (const [k, v] of res.headers.entries()) {
      responseHeaders[k] = v;
    }

    const text = await res.text();
    try {
      data = JSON.parse(text);
    } catch {
      data = { _raw: text };
    }

    if (res.ok) {
      responseCache.set(url, data);
    } else {
      error = `HTTP ${status}`;
    }
  } catch (err) {
    error = err.message ?? String(err);
  }

  const entry = {
    ts: startedAt,
    method,
    url,
    status,
    ok: !error,
    error: error ?? null,
    data,
    headers: responseHeaders,
    cached: null,
  };

  logEntry?.(entry);

  if (error) {
    const cached = responseCache.get(url);
    return { ok: false, error, status, headers: responseHeaders, cached: cached ?? null };
  }

  return { ok: true, data, status, headers: responseHeaders, cached: null };
}
