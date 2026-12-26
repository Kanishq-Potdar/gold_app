/**
 * Section 7 — Raw Response Log
 * Scrollable log of every API call made from this dashboard.
 * Shows: timestamp, method, endpoint, status badge, expandable raw JSON.
 */
import { useState } from 'react';
import { StatusBadge } from '../components/StatusBadge';
import { SectionHeader } from '../components/SectionHeader';
import { useLog } from '../store/logStore';
import styles from './sections.module.css';

function LogEntry({ entry }) {
  const [expanded, setExpanded] = useState(false);

  const statusVariant = entry.status >= 200 && entry.status < 300 ? 'ok'
    : entry.status === 0 ? 'error'
    : entry.status >= 400 ? 'error'
    : 'warn';

  const path = (() => {
    try { return new URL(entry.url).pathname + new URL(entry.url).search; }
    catch { return entry.url; }
  })();

  return (
    <div className={styles.logEntry}>
      <div className={styles.logHeader} onClick={() => setExpanded(e => !e)}>
        <span className={styles.logTs}>{entry.ts.slice(11, 23)}</span>
        <span className={styles.logMethod}>{entry.method}</span>
        <span className={styles.logPath} title={entry.url}>{path}</span>
        <StatusBadge variant={statusVariant}>
          {entry.status || (entry.error === 'SIMULATED_OFFLINE' ? 'OFFLINE' : 'ERR')}
        </StatusBadge>
        {entry.error && entry.error !== 'SIMULATED_OFFLINE' && (
          <span className={styles.logError}>{entry.error}</span>
        )}
        {entry.error === 'SIMULATED_OFFLINE' && (
          <StatusBadge variant="warn">SIMULATED</StatusBadge>
        )}
        <span className={styles.logToggle}>{expanded ? '▾' : '▸'}</span>
      </div>

      {expanded && (
        <div className={styles.logBody}>
          {entry.data != null && (
            <>
              <div className={styles.logSection}>Response JSON</div>
              <pre className={styles.logJson}>{JSON.stringify(entry.data, null, 2)}</pre>
            </>
          )}
          {entry.cached != null && (
            <>
              <div className={styles.logSection}>Fallback Cache</div>
              <pre className={styles.logJson}>{JSON.stringify(entry.cached, null, 2)}</pre>
            </>
          )}
          {Object.keys(entry.headers ?? {}).length > 0 && (
            <>
              <div className={styles.logSection}>Response Headers</div>
              <pre className={styles.logJson}>
                {Object.entries(entry.headers).map(([k, v]) => `${k}: ${v}`).join('\n')}
              </pre>
            </>
          )}
        </div>
      )}
    </div>
  );
}

export default function RawResponseLog() {
  const { log, clearLog } = useLog();

  const copyAll = () => {
    const text = log.map(e =>
      `[${e.ts}] ${e.method} ${e.url} → ${e.status}\n${JSON.stringify(e.data ?? e.error, null, 2)}`
    ).join('\n\n---\n\n');
    navigator.clipboard.writeText(text).catch(() => {});
  };

  return (
    <section className={styles.section} id="raw-log-section">
      <SectionHeader number="7" title="Raw Response Log">
        <span className={styles.muted}>{log.length} entries</span>
        <button className={styles.btnSm} onClick={copyAll} id="log-copy-btn">Copy All</button>
        <button className={styles.btnSm} onClick={clearLog} id="log-clear-btn">Clear</button>
      </SectionHeader>

      {log.length === 0 && (
        <div className={styles.emptyLog}>
          No requests logged yet. Use the panels above to fire API calls.
        </div>
      )}

      <div className={styles.logScroll} id="log-scroll-area">
        {log.map(entry => (
          <LogEntry key={entry.id} entry={entry} />
        ))}
      </div>
    </section>
  );
}
