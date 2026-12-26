/**
 * Section 5 — Offline / Staleness Simulator
 * - Toggle to set apiState.simulateOffline
 * - Debug input to fake fetched_at timestamp
 * - Computes "X hours ago" string with escalation indicators
 */
import { useState, useEffect } from 'react';
import { SectionHeader } from '../components/SectionHeader';
import { StatusBadge } from '../components/StatusBadge';
import { apiState } from '../api';
import styles from './sections.module.css';

function hoursAgo(isoString) {
  if (!isoString) return null;
  const ms = Date.now() - new Date(isoString).getTime();
  if (isNaN(ms)) return null;
  return ms / 3_600_000;
}

function humanAgo(h) {
  if (h == null) return '—';
  if (h < 1/60) return 'just now';
  if (h < 1) return `${Math.round(h * 60)}m ago`;
  if (h < 24) return `${h.toFixed(1)}h ago`;
  return `${(h / 24).toFixed(1)}d ago`;
}

function stalenessVariant(h) {
  if (h == null) return 'neutral';
  if (h > 24) return 'error';
  if (h > 4)  return 'warn';
  return 'ok';
}

export default function OfflineSimulator({ liveData, onOfflineChange }) {
  const [offline, setOffline] = useState(false);
  const [fakeTs, setFakeTs] = useState('');
  const [relativeInput, setRelativeInput] = useState('');
  const [tick, setTick] = useState(0);

  // Tick every 5s so "X ago" updates live
  useEffect(() => {
    const id = setInterval(() => setTick(t => t + 1), 5000);
    return () => clearInterval(id);
  }, []);

  const toggleOffline = () => {
    const next = !offline;
    setOffline(next);
    apiState.simulateOffline = next;
    onOfflineChange?.(next);
  };

  // Resolve effective timestamp
  let effectiveTs = fakeTs || liveData?.fetched_at || null;

  // Handle relative offset like "-25h" or "-90m"
  function applyRelative() {
    const m = relativeInput.match(/^-?\s*(\d+(?:\.\d+)?)\s*(h|m|d)$/i);
    if (!m) return;
    const val = parseFloat(m[1]);
    const unit = m[2].toLowerCase();
    const ms = unit === 'h' ? val * 3_600_000
              : unit === 'm' ? val * 60_000
              : val * 86_400_000;
    const ts = new Date(Date.now() - ms).toISOString();
    setFakeTs(ts);
    setRelativeInput('');
  }

  const h = hoursAgo(effectiveTs);
  const variant = stalenessVariant(h);

  return (
    <section className={styles.section}>
      <SectionHeader number="5" title="Offline / Staleness Simulator" />

      <div className={styles.offlineGrid}>
        {/* Offline Toggle */}
        <div className={styles.card}>
          <div className={styles.cardTitle}>API Reachability</div>
          <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
            <button
              id="offline-toggle-btn"
              className={`${styles.btn} ${offline ? styles.btnDanger : ''}`}
              onClick={toggleOffline}
            >
              {offline ? '🔴 Offline (simulated)' : '🟢 Online'}
            </button>
            {offline && <StatusBadge variant="error">FETCH BLOCKED</StatusBadge>}
          </div>
          {offline && (
            <p className={styles.hint} style={{ marginTop: 8 }}>
              All API fetches will be intercepted. Sections with cached data will show it with a CACHED badge.
            </p>
          )}
        </div>

        {/* Timestamp override */}
        <div className={styles.card}>
          <div className={styles.cardTitle}>Fake <code>fetched_at</code> Timestamp</div>
          <div className={styles.row}>
            <input
              id="fake-ts-absolute"
              className={styles.input}
              type="datetime-local"
              value={fakeTs ? fakeTs.slice(0, 16) : ''}
              onChange={e => setFakeTs(e.target.value ? new Date(e.target.value).toISOString() : '')}
              style={{ flex: 1 }}
            />
            <button className={styles.btnSm} onClick={() => setFakeTs('')}>Clear</button>
          </div>

          <div className={styles.row} style={{ marginTop: 8 }}>
            <span className={styles.muted}>Or relative offset:</span>
            <input
              id="fake-ts-relative"
              className={styles.input}
              placeholder="-25h  /  -90m  /  -2d"
              value={relativeInput}
              onChange={e => setRelativeInput(e.target.value)}
              onKeyDown={e => e.key === 'Enter' && applyRelative()}
              style={{ flex: 1 }}
            />
            <button className={styles.btnSm} onClick={applyRelative}>Apply</button>
          </div>
        </div>

        {/* Staleness display */}
        <div className={styles.card}>
          <div className={styles.cardTitle}>Staleness Indicator</div>
          <div className={styles.stalenessRow}>
            <span className={styles.staleBig}>{humanAgo(h)}</span>
            <StatusBadge variant={variant}>
              {variant === 'ok'      && 'FRESH'}
              {variant === 'warn'    && '>4h — stale warning'}
              {variant === 'error'   && '>24h — MAY BE OUTDATED'}
              {variant === 'neutral' && 'NO TIMESTAMP'}
            </StatusBadge>
          </div>
          {effectiveTs && (
            <div className={styles.muted} style={{ marginTop: 8, fontSize: '0.78rem' }}>
              Effective ts: {new Date(effectiveTs).toLocaleString()}
              {fakeTs && <StatusBadge variant="warn" style={{ marginLeft: 8 }}>FAKED</StatusBadge>}
            </div>
          )}
          {h != null && (
            <div className={styles.muted} style={{ marginTop: 4, fontSize: '0.78rem' }}>
              {h.toFixed(2)} hours ago
            </div>
          )}
        </div>
      </div>
    </section>
  );
}
