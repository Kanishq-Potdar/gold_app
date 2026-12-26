/**
 * Section 2 — Local Markup Tester
 * Accepts ₹ absolute or % relative markup per metal.
 * Shows base vs. adjusted rate side by side.
 * Persists to localStorage.
 */
import { useState, useEffect } from 'react';
import { SectionHeader } from '../components/SectionHeader';
import { METALS } from '../config';
import styles from './sections.module.css';

const STORAGE_KEY = 'mkb_qa_markups';
const METAL_LABELS = { gold: 'Gold', silver: 'Silver', platinum: 'Platinum' };

// Sample base rates (rupees per gram) — overridden if live prices exist
const SAMPLE_BASES = { gold: 7200, silver: 85, platinum: 3100 };

function parseMarkup(raw) {
  if (!raw || raw.trim() === '') return { mode: 'abs', value: 0, valid: true };
  const s = raw.trim().replace(/^₹\s*/, '');
  const isPct = s.endsWith('%');
  const num = parseFloat(isPct ? s.slice(0, -1) : s);
  if (isNaN(num)) return { mode: 'abs', value: 0, valid: false };
  return { mode: isPct ? 'pct' : 'abs', value: num, valid: true };
}

function applyMarkup(base, markup) {
  if (!markup.valid || base == null) return null;
  return markup.mode === 'pct'
    ? base * (1 + markup.value / 100)
    : base + markup.value;
}

export default function LocalMarkupTester({ livePrices }) {
  const [inputs, setInputs] = useState(() => {
    try {
      const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) ?? '{}');
      return saved;
    } catch { return {}; }
  });

  useEffect(() => {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(inputs));
  }, [inputs]);

  const fmt = (n) => n != null
    ? `₹ ${Number(n).toLocaleString('en-IN', { maximumFractionDigits: 2 })}`
    : '—';

  return (
    <section className={styles.section}>
      <SectionHeader number="2" title="Local Markup Tester" />
      <p className={styles.hint}>
        Enter a premium as <code>₹ 500</code> (absolute) or <code>5%</code> (relative). Values persist in localStorage.
        Base rates come from the Live Prices panel if available, otherwise sample values are shown.
      </p>

      <table className={styles.table} id="markup-table">
        <thead>
          <tr>
            <th>Metal</th>
            <th>Base Rate (₹/g)</th>
            <th>Markup Input</th>
            <th>Parsed</th>
            <th>Adjusted Rate (₹/g)</th>
            <th>Diff</th>
          </tr>
        </thead>
        <tbody>
          {METALS.map(metal => {
            const base = livePrices?.[metal] ?? SAMPLE_BASES[metal];
            const raw = inputs[metal] ?? '';
            const markup = parseMarkup(raw);
            const adjusted = applyMarkup(base, markup);
            const diff = adjusted != null ? adjusted - base : null;

            return (
              <tr key={metal}>
                <td><strong>{METAL_LABELS[metal]}</strong></td>
                <td className={styles.mono}>{fmt(base)}{livePrices ? '' : ' *'}</td>
                <td>
                  <input
                    id={`markup-input-${metal}`}
                    className={`${styles.input} ${!markup.valid ? styles.inputError : ''}`}
                    value={raw}
                    placeholder="e.g. ₹ 200 or 3%"
                    onChange={e => setInputs(prev => ({ ...prev, [metal]: e.target.value }))}
                  />
                </td>
                <td className={styles.mono} style={{ color: markup.valid ? 'var(--text-secondary)' : 'var(--error)' }}>
                  {markup.valid
                    ? markup.mode === 'pct'
                      ? `+${markup.value}%`
                      : `+₹ ${markup.value}`
                    : 'invalid'
                  }
                </td>
                <td className={styles.mono}>{fmt(adjusted)}</td>
                <td className={styles.mono} style={{ color: diff != null && diff > 0 ? 'var(--success)' : 'var(--text-secondary)' }}>
                  {diff != null ? (diff >= 0 ? '+' : '') + fmt(diff) : '—'}
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
      {!livePrices && <p className={styles.footnote}>* Using sample base rates. Fetch live prices in Section 1 first.</p>}
    </section>
  );
}
