/**
 * App.jsx — Root layout for the Metal Prices QA Dashboard.
 * Wires together all 7 sections and manages shared state
 * (live prices data passed down to markup/calculator panels).
 */
import { useState, useCallback } from 'react';
import { LogProvider } from './store/logStore';
import LivePricesPanel   from './sections/LivePricesPanel';
import LocalMarkupTester from './sections/LocalMarkupTester';
import ChartRangeTester  from './sections/ChartRangeTester';
import CalculatorTester  from './sections/CalculatorTester';
import OfflineSimulator  from './sections/OfflineSimulator';
import CacheBehaviorPanel from './sections/CacheBehaviorPanel';
import RawResponseLog    from './sections/RawResponseLog';
import { API_BASE, ENDPOINTS } from './config';
import styles from './App.module.css';

function EnvBanner() {
  return (
    <div className={styles.envBanner}>
      <div className={styles.envItem}>
        <span className={styles.envLabel}>API Base</span>
        <code>{API_BASE}</code>
      </div>
      {Object.values(ENDPOINTS).map(ep => (
        <div key={ep.name} className={styles.envItem}>
          <span className={styles.envLabel}>{ep.name}</span>
          <code style={{ color: ep.isStub ? '#f5a623' : '#34d399' }}>
            {ep.isStub ? '⚠ STUB ' : ''}{ep.path}
          </code>
        </div>
      ))}
      {Object.values(ENDPOINTS).some(e => e.isStub) && (
        <div className={styles.envItem}>
          <span className={styles.envLabel}>Note</span>
          <span style={{ color: '#f5a623', fontSize: '0.78rem' }}>
            Edit <code>.env</code> to wire up real URLs — remove the <code>STUB:</code> prefix.
          </span>
        </div>
      )}
    </div>
  );
}

export default function App() {
  // Live prices data shared across sections 2 and 4
  const [livePrices, setLivePrices] = useState(null);
  const [liveData, setLiveData]     = useState(null);
  const [isOffline, setIsOffline]   = useState(false);

  const handleLiveData = useCallback((data) => {
    setLiveData(data);
    setLivePrices(data?.prices ?? null);
  }, []);

  return (
    <LogProvider>
      <div className={styles.shell}>
        {/* ── Top bar ── */}
        <header className={styles.topbar}>
          <div className={styles.topbarLeft}>
            <div className={styles.logo}>⚙</div>
            <div>
              <div className={styles.appTitle}>Metal Prices — QA Dashboard</div>
              <div className={styles.appSub}>
                Internal developer tool ·{' '}
                {new Date().toLocaleDateString('en-IN', {
                  weekday: 'long', year: 'numeric', month: 'long', day: 'numeric'
                })}
              </div>
            </div>
          </div>
          {isOffline && (
            <div className={styles.offlinePill}>🔴 OFFLINE MODE</div>
          )}
        </header>

        {/* ── Env config banner ── */}
        <EnvBanner />

        {/* ── Sections ── */}
        <main className={styles.main}>
          <LivePricesPanel onDataFetched={handleLiveData} />
          <LocalMarkupTester livePrices={livePrices} />
          <ChartRangeTester />
          <CalculatorTester livePrices={livePrices} />
          <OfflineSimulator liveData={liveData} onOfflineChange={setIsOffline} />
          <CacheBehaviorPanel />
          <RawResponseLog />
        </main>
      </div>
    </LogProvider>
  );
}
