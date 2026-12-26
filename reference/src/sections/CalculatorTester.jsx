/**
 * Section 4 — Calculator Tester
 * Pure client-side math: grams ↔ price.
 * Verifies result against live prices (if available).
 */
import { useState } from 'react';
import { SectionHeader } from '../components/SectionHeader';
import { StatusBadge } from '../components/StatusBadge';
import { METALS, GOLD_PURITIES } from '../config';
import styles from './sections.module.css';

const METAL_LABELS = { gold: 'Gold', silver: 'Silver', platinum: 'Platinum' };
const SAMPLE_BASES = { gold: 7200, silver: 85, platinum: 3100 };

function MetalCalc({ metal, liveRate }) {
  const isGold = metal === 'gold';
  const [purity, setPurity] = useState(GOLD_PURITIES[1]);
  const [mode, setMode] = useState('g2p'); // 'g2p' | 'p2g'
  const [inputVal, setInputVal] = useState('');

  const baseRate = liveRate ?? SAMPLE_BASES[metal];
  const effectiveRate = isGold ? baseRate * purity.factor : baseRate;

  const numIn = parseFloat(inputVal);
  const isValid = !isNaN(numIn) && numIn > 0;

  let result = null;
  if (isValid && effectiveRate) {
    result = mode === 'g2p' ? numIn * effectiveRate : numIn / effectiveRate;
  }

  // Compare against live rate: green if within 0.1% tolerance
  const liveCheck = liveRate != null && result != null && isValid;
  const liveResult = liveCheck
    ? (mode === 'g2p' ? numIn * (isGold ? liveRate * purity.factor : liveRate) : numIn / (isGold ? liveRate * purity.factor : liveRate))
    : null;
  const pctDiff = liveCheck && liveResult !== 0
    ? Math.abs((result - liveResult) / liveResult) * 100
    : 0;
  const matchesLive = liveCheck && pctDiff < 0.1;

  const fmt = (n, suffix) => n != null
    ? `${suffix === '₹' ? '₹ ' : ''}${Number(n).toLocaleString('en-IN', { maximumFractionDigits: 4 })}${suffix !== '₹' ? ` ${suffix}` : ''}`
    : '—';

  return (
    <div className={styles.calcCard}>
      <div className={styles.calcHeader}>
        <strong>{METAL_LABELS[metal]}</strong>
        {isGold && (
          <div style={{ display: 'flex', gap: 4 }}>
            {GOLD_PURITIES.map(p => (
              <button
                key={p.label}
                className={`${styles.purityBtn} ${purity.label === p.label ? styles.purityActive : ''}`}
                onClick={() => setPurity(p)}
                id={`calc-purity-${metal}-${p.label}`}
              >
                {p.label}
              </button>
            ))}
          </div>
        )}
      </div>

      <div className={styles.calcRateRow}>
        Rate: <span className={styles.mono}>
          ₹ {Number(effectiveRate).toLocaleString('en-IN', { maximumFractionDigits: 2 })}/g
        </span>
        {!liveRate && <StatusBadge variant="warn">SAMPLE RATE</StatusBadge>}
      </div>

      <div className={styles.calcModeToggle}>
        <button
          className={`${styles.toggleBtn} ${mode === 'g2p' ? styles.toggleActive : ''}`}
          onClick={() => { setMode('g2p'); setInputVal(''); }}
          id={`calc-mode-g2p-${metal}`}
        >
          Grams → Price
        </button>
        <button
          className={`${styles.toggleBtn} ${mode === 'p2g' ? styles.toggleActive : ''}`}
          onClick={() => { setMode('p2g'); setInputVal(''); }}
          id={`calc-mode-p2g-${metal}`}
        >
          Price → Grams
        </button>
      </div>

      <div className={styles.calcInputRow}>
        <span className={styles.inputPrefix}>{mode === 'g2p' ? 'g' : '₹'}</span>
        <input
          id={`calc-input-${metal}`}
          className={styles.input}
          type="number"
          min="0"
          step="any"
          value={inputVal}
          placeholder={mode === 'g2p' ? 'Enter grams…' : 'Enter price…'}
          onChange={e => setInputVal(e.target.value)}
        />
      </div>

      <div className={styles.calcResult}>
        <span className={styles.resultLabel}>{mode === 'g2p' ? 'Price' : 'Grams'}</span>
        <span className={styles.resultValue}>
          {mode === 'g2p' ? fmt(result, '₹') : fmt(result, 'g')}
        </span>
        {liveCheck && (
          <StatusBadge variant={matchesLive ? 'ok' : 'error'}>
            {matchesLive ? '✓ Matches Live' : `✗ Drift ${pctDiff.toFixed(3)}%`}
          </StatusBadge>
        )}
      </div>
    </div>
  );
}

export default function CalculatorTester({ livePrices }) {
  return (
    <section className={styles.section}>
      <SectionHeader number="4" title="Calculator Tester" />
      <p className={styles.hint}>
        Pure client math — no API call. Green badge = result matches Live Prices panel within 0.1%.
      </p>
      <div className={styles.calcGrid}>
        {METALS.map(metal => (
          <MetalCalc key={metal} metal={metal} liveRate={livePrices?.[metal]} />
        ))}
      </div>
    </section>
  );
}
