"use client";
import type { RuleFix, RuleReport } from "@/lib/plan-rules";
import styles from "./plan-rules-panel.module.css";

const fa = (n: number) => n.toLocaleString("fa-IR", { useGrouping: false });
const SCALE = 35; // percent shown across the whole bar

/** Approved by the owner on 2026-12-25 (mockup rules-desktop/phone). */
export function PlanRulesPanel({ report, onFix, disabled }: { report: RuleReport; onFix: (fix: RuleFix) => void; disabled?: boolean }) {
  if (!report.applies) return null;
  const n = report.issues.length;
  return <section className={styles.panel} aria-label="بررسی قوانین برنامه">
    <h2>بررسی قوانین برنامه</h2>
    <p className={styles.sub}>دوازدهم تجربی</p>
    {n ? <div className={styles.alert} role="status">{fa(n)} مورد باید اصلاح شود؛ تا اصلاح نشود انتشار ممکن نیست.</div>
      : <div className={styles.ok} role="status">برنامه همهٔ قوانین را رعایت کرده است.</div>}
    <h3 className={styles.sharesTitle}>سهم درس‌ها از {fa(Math.round(report.countedMinutes / 6) / 10)} ساعت هفته</h3>
    <p className={styles.sub}>بدون باکس‌های آزمون، تحلیل و رفع اشکال آزمون</p>
    <div className={styles.shares}>
      {report.shares.map(row => <div key={row.group} className={`${styles.share} ${row.ok ? "" : styles.bad}`}>
        <strong>{row.label}</strong>
        <div className={styles.track} aria-hidden="true">
          <span className={styles.band} style={{ right: `${row.min / SCALE * 100}%`, width: `${(row.max - row.min) / SCALE * 100}%` }} />
          <span className={styles.fill} style={{ width: `${Math.min(100, row.percent / SCALE * 100)}%` }} />
        </div>
        <span className={styles.value}>{fa(Math.round(row.percent))}٪ · هدف {fa(row.min)} تا {fa(row.max)}٪</span>
      </div>)}
    </div>
    {n > 0 && <><hr className={styles.divider} />
      <h3 className={styles.issuesTitle}>موارد نیازمند اصلاح</h3>
      <ul className={styles.issues}>
        {report.issues.map(issue => <li key={issue.id} className={styles.issue}>
          <span className={styles.dot} aria-hidden="true" />
          <span className={styles.text}><strong>{issue.title}</strong>{issue.detail && <span>{issue.detail}</span>}</span>
          {issue.fix ? <button type="button" className={styles.fix} disabled={disabled} onClick={() => onFix(issue.fix!.action)}>{issue.fix.label}</button>
            : <span className={styles.manual}>اصلاح دستی</span>}
        </li>)}
      </ul></>}
    {report.passed > 0 && <div className={styles.passed}><span className={styles.dot} aria-hidden="true" />{fa(report.passed)} قانون دیگر رعایت شده</div>}
  </section>;
}
