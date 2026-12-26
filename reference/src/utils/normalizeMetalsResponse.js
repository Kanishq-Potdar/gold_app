/**
 * normalizeMetalsResponse.js
 *
 * Converts the raw metals.dev API response into the internal shape used by
 * LivePricesPanel (and any other consumer of the /latest endpoint):
 *
 *   { prices: { gold, silver, platinum }, fetched_at, source }
 *
 * Key transformations:
 *  - Unit conversion: metals.dev returns prices per troy ounce (toz).
 *    Divide by TROY_OZ_TO_GRAMS (31.1035) to get price per gram.
 *  - The `prices.*` values are the 24K (pure spot) per-gram rate.
 *    Purity multipliers (22K=22/24, 18K=18/24, 14K=14/24) are applied by
 *    the panel's UI layer so the user can switch purity without re-fetching.
 *  - `fetched_at` is sourced from `timestamps.metal` in the API response,
 *    which reflects when metals.dev last updated the metal prices.
 */

/** 1 troy ounce = 31.1035 grams (exact, by definition). */
const TROY_OZ_TO_GRAMS = 31.1035;

/**
 * @param {number|null|undefined} pricePerToz  Price in INR per troy ounce.
 * @returns {number|null}  Price in INR per gram, or null if input is missing.
 */
function toPerGram(pricePerToz) {
  return pricePerToz != null ? pricePerToz / TROY_OZ_TO_GRAMS : null;
}

/**
 * Normalises a metals.dev `/v1/latest` response into the dashboard's
 * internal data shape.
 *
 * @param {object} raw  The parsed JSON body from metals.dev.
 * @returns {{
 *   prices: { gold: number|null, silver: number|null, platinum: number|null },
 *   fetched_at: string|null,
 *   source: string,
 * }}
 */
export function normalizeMetalsResponse(raw) {
  const metals    = raw?.metals     ?? {};
  const stamps    = raw?.timestamps ?? {};
  const currency  = raw?.currency   ?? 'INR';

  return {
    prices: {
      gold:      toPerGram(metals.gold),
      silver:    toPerGram(metals.silver),
      platinum:  toPerGram(metals.platinum),
    },
    fetched_at: stamps.metal ?? null,
    source: `metals.dev · ${currency}/g · spot (24K base)`,
  };
}
