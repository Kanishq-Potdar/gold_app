/**
 * Section 6 — Cache Behavior Panel
 * Fires N rapid requests to /latest and compares response timestamps/headers
 * to verify whether the edge cache (~60s) is being hit.
 */
import { useState, useCallback } from 'react';
import { SectionHeader } from '../components/SectionHeader';
import { StatusBadge, StubBadge } from '../components/StatusBadge';
import { ENDPOINTS } from '../config';
import { apiFetch } from '../api';
import { useLog } from '../store/logStore';
import styles from './sections.module.css';

function cacheVariant(headers) {
  const xCache = (headers?.['x-cache'] ?? headers?.['cf-cache-status'] ?? '').toLowerCase();
  if (xCache.includes('hit'))  return 'hit';
  if (xCache.includes('miss')) return 'miss';
  return 'neutral';
}

function cacheLabel(headers) {
  return headers?.['x-cache']
    ?? headers?.['cf-cache-status']
    ?? headers?.['x-vercel-cache']
    ?? '—';
}

export default function CacheBehaviorPanel() {
  const { addEntry } = useLog();
  const ep = ENDPOINTS.latest;

  const [n, setN]           = useState(5);
  const [delay, setDelay]   = useState(200);
  const [running, setRunning] = useState(false);
  const [results, setResults] = useState([]);

  const fire = useCallback(async () => {
    if (ep.isStub || running) return;
    setRunning(true);
    setResults([]);

    const newResults = [];
    for (let i = 0; i < n; i++) {
      const start = performance.now();
      const res = await apiFetch(ep.url, { logEntry: addEntry });
      const elapsed = Math.round(performance.now() - start);

      newResults.push({
        seq: i + 1,
        ts: new Date().toISOString(),
        status: res.status,
        ok: res.ok,
        elapsed,
        fetched_at: res.data?.fetched_at ?? '—',
        cacheStatus: cacheLabel(res.headers),
        age: res.headers?.['age'] ?? '—',
        variant: res.ok ? cacheVariant(res.headers) : 'error',
        headers: res.headers,
      });

      setResults([...newResults]);

      if (i < n - 1 && delay > 0) {
        await new Promise(r => setTimeout(r, delay));
      }
    }

    setRunning(false);
  }, [ep, n, delay, running, addEntry]);

  // Check if all fetched_at timestamps are identical (strong cache-hit indicator)
  const timestamps = results.map(r => r.fetched_at).filter(t => t !== '—');
  const allSameTs = timestamps.length > 1 && timestamps.every(t => t === timestamps[0]);

  return (
    <section className={styles.section}>
      <SectionHeader number="6" title="Cache Behavior Panel">
        {ep.isStub && <StubBadge />}
      </SectionHeader>

      {ep.isStub && (
        <div className={styles.stubNotice}>
          Endpoint <code>{ep.path}</code> is not yet implemented. Cache header analysis will be unavailable.
        </div>
      )}

      <div className={styles.row} style={{ gap: 12, marginBottom: 16 }}>
        <label className={styles.inlineLabel}>
          Requests:
          <input
            id="cache-n-input"
            type="number"
            className={styles.input}
            style={{ width: 60 }}
            min={1} max={20}
            value={n}
            onChange={e => setN(Math.min(20, Math.max(1, parseInt(e.target.value) || 1)))}
            disabled={running}
          />
        </label>
        <label className={styles.inlineLabel}>
          Delay (ms):
          <input
            id="cache-delay-input"
            type="number"
            className={styles.input}
            style={{ width: 80 }}
            min={0}
            value={delay}
            onChange={e => setDelay(Math.max(0, parseInt(e.target.value) || 0))}
            disabled={running}
          />
        </label>
        <button
          id="cache-fire-btn"
          className={styles.btn}
          onClick={fire}
          disabled={ep.isStub || running}
        >
          {running ? `⟳ Firing… (${results.length}/${n})` : `▶ Fire ${n} Requests`}
        </button>
        {results.length > 0 && (
          <button className={styles.btnSm} onClick={() => setResults([])}>Clear</button>
        )}
      </div>

      {allSameTs && results.length > 1 && (
        <div className={styles.successBanner}>
          ✓ All {results.length} responses share the same <code>fetched_at</code> — edge cache is being hit.
        </div>
      )}

      {results.length > 0 && (
        <div className={styles.tableWrapper}>
          <table className={styles.table} id="cache-results-table">
            <thead>
              <tr>
                <th>#</th>
                <th>Time</th>
                <th>Status</th>
                <th>Elapsed</th>
                <th>X-Cache</th>
                <th>Age</th>
                <th>fetched_at</th>
              </tr>
            </thead>
            <tbody>
              {results.map(r => (
                <tr key={r.seq}>
                  <td className={styles.mono}>{r.seq}</td>
                  <td className={styles.mono}>{r.ts.slice(11, 23)}</td>
                  <td>
                    <StatusBadge variant={r.ok ? 'ok' : 'error'}>{r.status || 'ERR'}</StatusBadge>
                  </td>
                  <td className={styles.mono}>{r.elapsed}ms</td>
                  <td>
                    <StatusBadge variant={r.variant}>{r.cacheStatus}</StatusBadge>
                  </td>
                  <td className={styles.mono}>{r.age}</td>
                  <td className={styles.mono} style={{ fontSize: '0.75rem' }}>
                    {r.fetched_at !== '—' ? new Date(r.fetched_at).toLocaleTimeString() : '—'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}
