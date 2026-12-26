/**
 * config.js — Reads VITE_ env vars and exports typed endpoint descriptors.
 * Endpoints prefixed with "STUB:" will show a NOT IMPLEMENTED badge in the UI.
 */

export const API_BASE = import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:54321/functions/v1';

function parseEndpoint(raw, name) {
  if (!raw) {
    return { name, path: null, isStub: true, url: null };
  }
  const isStub = raw.startsWith('STUB:');
  const path = isStub ? raw.slice(5) : raw;
  const isAbsolute = path.startsWith('http://') || path.startsWith('https://');
  return {
    name,
    path,
    isStub,
    url: isStub ? null : (isAbsolute ? path : `${API_BASE}${path}`),
  };
}

export const ENDPOINTS = {
  latest:  parseEndpoint(import.meta.env.VITE_ENDPOINT_LATEST,  'Latest Prices'),
  history: parseEndpoint(import.meta.env.VITE_ENDPOINT_HISTORY, 'Price History'),
};

/** Gold purity multipliers (fraction of pure gold). */
export const GOLD_PURITIES = [
  { label: '24K', factor: 1.0 },
  { label: '22K', factor: 22 / 24 },
  { label: '18K', factor: 18 / 24 },
  { label: '14K', factor: 14 / 24 },
];

/** Metals tracked in this app. */
export const METALS = ['gold', 'silver', 'platinum'];

/**
 * Expected minimum data-point counts per range (for flagging sparse returns).
 * Adjust to match your backend's downsampling strategy.
 */
export const RANGE_THRESHOLDS = {
  today: 1,
  '1w':  7,
  '1m':  28,
};
