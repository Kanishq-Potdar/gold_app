/**
 * Section 3 — Chart Range Tester
 * Calls the history endpoint for each metal × range combination.
 * Renders an SVG sparkline and shows raw data-point count.
 * Flags in red if count is below threshold.
 */
import { useState, useCallback } from 'react';
import { SectionHeader } from '../components/SectionHeader';
import { StatusBadge, StubBadge } from '../components/StatusBadge';
import { ENDPOINTS, METALS, RANGE_THRESHOLDS } from '../config';
import { apiFetch } from '../api';
import { useLog } from '../store/logStore';
import styles from './sections.module.css';

const METAL_LABELS = { gold: 'Gold', silver: 'Silver', platinum: 'Platinum' };
const RANGES = ['today', '1w', '1m'];
const RANGE_LABELS = { today: 'Today', '1w': '1 Week', '1m': '1 Month' };

function Sparkline({ points }) {
  if (!points || points.length < 2) {
    return <div className={styles.sparkEmpty}>No data</div>;
  }

  const W = 220, H = 50, PAD = 4;
  const vals = points.map(p => Number(p.price ?? p.value ?? p.close ?? p[1] ?? 0));
  const min = Math.min(...vals), max = Math.max(...vals);
  const range = max - min || 1;

  const pts = vals.map((v, i) => {
    const x = PAD + (i / (vals.length - 1)) * (W - PAD * 2);
    const y = H - PAD - ((v - min) / range) * (H - PAD * 2);
    return `${x},${y}`;
  }).join(' ');

  return (
    <svg width={W} height={H} style={{ display: 'block' }}>
      <polyline
        points={pts}
        fill="none"
        stroke="var(--accent)"
        strokeWidth="1.5"
        strokeLinejoin="round"
        strokeLinecap="round"
      />
    </svg>
  );
}

function RangeCell({ metal, range, ep }) {
  const { addEntry } = useLog();
  const [result, setResult] = useState(null);
  const [loading, setLoading] = useState(false);

  const threshold = RANGE_THRESHOLDS[range] ?? 1;

  const fetch = useCallback(async () => {
    if (ep.isStub) return;
    setLoading(true);
    const url = `${ep.url}?metal=${metal}&range=${range}`;
    const res = await apiFetch(url, { logEntry: addEntry });
    setLoading(false);
    setResult(res);
  }, [ep, metal, range, addEntry]);

  if (ep.isStub) {
    return <td className={styles.td}><StubBadge /></td>;
  }

  const points = result?.data?.prices ?? result?.data?.data ?? result?.data ?? [];
  const count = Array.isArray(points) ? points.length : 0;
  const isSparse = result && count < threshold;
  const isEmpty  = result && count === 0;

  return (
    <td className={styles.td}>
      {!result && !loading && (
        <button className={styles.btnSm} onClick={fetch} id={`chart-fetch-${metal}-${range}`}>Fetch</button>
      )}
      {loading && <span className={styles.muted}>Fetching…</span>}
      {result && !result.ok && (
        <StatusBadge variant="error">ERROR: {result.error}</StatusBadge>
      )}
      {result?.ok && (
        <div>
          <Sparkline points={points} />
          <div className={styles.countRow}>
            <span className={styles.mono}>{count} pts</span>
            {isEmpty  && <StatusBadge variant="error">EMPTY</StatusBadge>}
            {!isEmpty && isSparse && <StatusBadge variant="warn">SPARSE (&lt;{threshold})</StatusBadge>}
            {!isEmpty && !isSparse && <StatusBadge variant="ok">OK</StatusBadge>}
            <button className={styles.btnSm} onClick={() => { setResult(null); setTimeout(fetch, 50); }}>↻</button>
          </div>
        </div>
      )}
    </td>
  );
}

export default function ChartRangeTester() {
  const ep = ENDPOINTS.history;

  return (
    <section className={styles.section}>
      <SectionHeader number="3" title="Chart Range Tester">
        {ep.isStub && <StubBadge />}
      </SectionHeader>

      {ep.isStub && (
        <div className={styles.stubNotice}>
          Endpoint <code>{ep.path}</code> is not yet implemented.
          Expected query: <code>?metal=gold&range=1w</code>
        </div>
      )}

      <div className={styles.tableWrapper}>
        <table className={styles.table} id="chart-range-table">
          <thead>
            <tr>
              <th>Metal</th>
              {RANGES.map(r => <th key={r}>{RANGE_LABELS[r]}</th>)}
            </tr>
          </thead>
          <tbody>
            {METALS.map(metal => (
              <tr key={metal}>
                <td><strong>{METAL_LABELS[metal]}</strong></td>
                {RANGES.map(range => (
                  <RangeCell key={range} metal={metal} range={range} ep={ep} />
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}
