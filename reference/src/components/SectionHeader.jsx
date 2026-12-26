import styles from './SectionHeader.module.css';

export function SectionHeader({ number, title, children }) {
  return (
    <div className={styles.header}>
      <div className={styles.title}>
        <span className={styles.number}>{number}</span>
        <h2>{title}</h2>
      </div>
      {children && <div className={styles.actions}>{children}</div>}
    </div>
  );
}
