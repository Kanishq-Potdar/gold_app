/**
 * Section 1 — Live Prices Panel
 * Fetches the /latest endpoint, shows price/gram for Gold/Silver/Platinum,
 * purity selector for Gold, fetched_at, and source.
 */
import { useState, useCallback } from 'react';
import { SectionHeader } from '../components/SectionHeader';
import { StatusBadge, StubBadge } from '../components/StatusBadge';
import { ENDPOINTS, GOLD_PURITIES, METALS } from '../config';
import { apiFetch } from '../api';
import { normalizeMetalsResponse } from '../utils/normalizeMetalsResponse';
import { useLog } from '../store/logStore';
import styles from './sections.module.css';

const METAL_LABELS = { gold: 'Gold', silver: 'Silver', platinum: 'Platinum' };
const METAL_SYMBOLS = { gold: '🥇', silver: '🥈', platinum: '⬡' };

export default function LivePricesPanel({ onDataFetched }) {
  const { addEntry } = useLog();
  const [data, setData]       = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError]     = useState(null);
  const [purity, setPurity]   = useState(GOLD_PURITIES[1]); // 22K default
  const [noCache, setNoCache] = useState(false);

  const ep = ENDPOINTS.latest;

  const fetchPrices = useCallback(async (bustCache = false) => {
    if (ep.isStub) return;
    setLoading(true);
    setError(null);
    const result = await apiFetch(ep.url, { logEntry: addEntry, noCache: bustCache });
    setLoading(false);
    if (result.ok) {
      const normalized = normalizeMetalsResponse(result.data);
      setData(normalized);
      onDataFetched?.(normalized);
    } else {
      setError(result.error);
      if (result.cached) setData(normalizeMetalsResponse(result.cached));
    }
  }, [ep, addEntry]);

  const fmt = (n) => n != null ? `₹ ${Number(n).toLocaleString('en-IN', { maximumFractionDigits: 2 })}` : '—';

  return (
    <section className={styles.section}>
      <SectionHeader number="1" title="Live Prices Panel">
        {ep.isStub
          ? <StubBadge />
          : <>
              <label className={styles.inlineLabel}>
                <input type="checkbox" checked={noCache} onChange={e => setNoCache(e.target.checked)} />
                Bypass cache
              </label>
              <button
                className={styles.btn}
                onClick={() => fetchPrices(noCache)}
                disabled={loading}
                id="live-refresh-btn"
              >
                {loading ? '⟳ Fetching…' : '↻ Refresh'}
              </button>
            </>
        }
      </SectionHeader>

      {ep.isStub && (
        <div className={styles.stubNotice}>
          Endpoint <code>{ep.path}</code> is not yet implemented. Update <code>.env</code> to wire up the real URL.
        </div>
      )}

      {error && <div className={styles.errorBanner}>⚠ {error}{data ? ' — showing cached data' : ''}</div>}

      {!ep.isStub && !data && !loading && (
        <p className={styles.hint}>Click Refresh to fetch prices.</p>
      )}

      {data && (
        <>
          <div className={styles.priceGrid}>
            {METALS.map(metal => {
              const raw = data?.prices?.[metal];
              const isGold = metal === 'gold';
              const adjustedPrice = isGold && raw != null ? raw * purity.factor : null;

              return (
                <div key={metal} className={styles.priceCard}>
                  <div className={styles.priceSymbol}>{METAL_SYMBOLS[metal]}</div>
                  <div className={styles.metalName}>{METAL_LABELS[metal]}</div>
                  {isGold && (
                    <div className={styles.purityRow}>
                      {GOLD_PURITIES.map(p => (
                        <button
                          key={p.label}
                          className={`${styles.purityBtn} ${purity.label === p.label ? styles.purityActive : ''}`}
                          onClick={() => setPurity(p)}
                          id={`purity-${p.label}`}
                        >
                          {p.label}
                        </button>
                      ))}
                    </div>
                  )}
                  <div className={styles.priceValue}>
                    {isGold ? fmt(adjustedPrice) : fmt(raw)}
                    <span className={styles.perGram}>/g</span>
                  </div>
                  {isGold && raw != null && (
                    <div className={styles.subPrice}>24K base: {fmt(raw)}</div>
                  )}
                  {raw == null && <StatusBadge variant="warn">NO DATA</StatusBadge>}
                </div>
              );
            })}
          </div>

          <div className={styles.metaRow}>
            <span><strong>Source:</strong> {data?.source ?? '—'}</span>
            <span><strong>Fetched at:</strong> {data?.fetched_at ? new Date(data.fetched_at).toLocaleString() : '—'}</span>
            {data?._fromCache && <StatusBadge variant="warn">CACHED</StatusBadge>}
          </div>
        </>
      )}
    </section>
  );
}
