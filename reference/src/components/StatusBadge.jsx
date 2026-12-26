/**
 * StatusBadge — renders coloured pill badges.
 * variant: 'stub' | 'ok' | 'error' | 'warn' | 'hit' | 'miss' | 'neutral'
 */
export function StatusBadge({ variant = 'neutral', children }) {
  const colors = {
    stub:    { bg: '#3d2c00', color: '#f5a623', border: '#f5a62355' },
    ok:      { bg: '#0d2e1a', color: '#34d399', border: '#34d39955' },
    error:   { bg: '#2e0d0d', color: '#f87171', border: '#f8717155' },
    warn:    { bg: '#2e2300', color: '#fbbf24', border: '#fbbf2455' },
    hit:     { bg: '#0d1f2e', color: '#60a5fa', border: '#60a5fa55' },
    miss:    { bg: '#2a1e00', color: '#fb923c', border: '#fb923c55' },
    neutral: { bg: '#1e1e2e', color: '#94a3b8', border: '#94a3b855' },
  };

  const c = colors[variant] ?? colors.neutral;

  return (
    <span style={{
      display: 'inline-flex',
      alignItems: 'center',
      gap: 4,
      padding: '2px 8px',
      borderRadius: 4,
      fontSize: '0.72rem',
      fontWeight: 700,
      letterSpacing: '0.5px',
      textTransform: 'uppercase',
      background: c.bg,
      color: c.color,
      border: `1px solid ${c.border}`,
      whiteSpace: 'nowrap',
    }}>
      {children}
    </span>
  );
}

/** Shorthand badge for NOT IMPLEMENTED endpoints */
export function StubBadge() {
  return <StatusBadge variant="stub">⚠ NOT IMPLEMENTED</StatusBadge>;
}
