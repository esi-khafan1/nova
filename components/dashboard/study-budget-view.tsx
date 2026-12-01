"use client";
import { useEffect, useMemo, useState } from "react";
import { createPlannerClient } from "@/lib/planner-api-client";
import { persianNumber } from "@/lib/persian-date";
import {
  budgetMonthName, budgetMonthRange, budgetSubjectLabel, defaultBudgetMonth, entryProgress, hasBudgetTargets,
  hoursText, monthProgress, percentText, visibleBudgetMonths, type BudgetEntry, type StudyBudget,
} from "@/lib/study-budget";

const fa = (value: number) => persianNumber.format(value);

function Bar({ label, value, detail, tone }: { label: string; value: number; detail: string; tone: "hours" | "tests" | "chapters" }) {
  return <div className={`sb-bar sb-${tone}`}>
    <div><span>{label} · <b>{percentText(value)}</b></span><span>{detail}</span></div>
    <div className="sb-track" role="progressbar" aria-label={label} aria-valuemin={0} aria-valuemax={100} aria-valuenow={Math.round(value * 100)}><i style={{ width: `${value * 100}%` }}/></div>
  </div>;
}

function EntryCard({ entry, canTick, onTick, busy }: { entry: BudgetEntry; canTick: boolean; onTick: (entry: BudgetEntry, chapter: string, done: boolean) => void; busy: boolean }) {
  const p = entryProgress(entry);
  if (p.overall === null) return null;
  const subject = budgetSubjectLabel(entry.subject, entry.grade);
  return <article className="sb-card">
    <div className="sb-card-head">
      <h4>{entry.kind === "review" ? entry.title : subject}{entry.kind === "review" && <small>{subject}</small>}</h4>
      <span className="sb-overall">{percentText(p.overall)}<small>کل</small></span>
    </div>
    {p.hours !== null && <Bar tone="hours" label="ساعت مطالعه" value={p.hours} detail={`${hoursText(entry.actual_minutes)} از ${hoursText(entry.target_minutes)}`}/>}
    {p.tests !== null && <Bar tone="tests" label="تست" value={p.tests} detail={`${fa(entry.actual_tests)} از ${fa(entry.target_tests)} تست`}/>}
    {p.chapters !== null && <Bar tone="chapters" label="فصل‌ها" value={p.chapters} detail={`${fa(p.done)} از ${fa(p.total)} فصل`}/>}
    {entry.chapters.length > 0 && <ul className="sb-chapter-list" aria-label={`فصل‌های ${subject}`}>{entry.chapters.map(chapter => {
      const done = entry.done_chapters.includes(chapter);
      return <li key={chapter} className={done ? "sb-done" : undefined}>{canTick
        ? <label><input type="checkbox" checked={done} disabled={busy} onChange={event => onTick(entry, chapter, event.target.checked)}/>{chapter}</label>
        : <>{done ? "✓ " : ""}{chapter}</>}</li>;
    })}</ul>}
  </article>;
}

/**
 * The student's annual budget and its progress. Renders nothing at all when
 * there is no budget or no month with a target (requirement: no empty chart).
 */
export function StudyBudgetView({ budget, today, audience }: { budget: StudyBudget | null | undefined; today: string; audience: "student" | "counselor" }) {
  const [entries, setEntries] = useState(budget?.entries ?? []);
  useEffect(() => setEntries(budget?.entries ?? []), [budget]);
  const current = useMemo(() => budget ? { ...budget, entries } : null, [budget, entries]);
  const months = useMemo(() => visibleBudgetMonths(current), [current]);
  const [selected, setSelected] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  if (!current || !months.length) return null;
  const month = months.find(m => m.index === selected) ?? defaultBudgetMonth(months, today);
  const rows = entries.filter(e => e.month_index === month.index && hasBudgetTargets(e));
  const subjects = rows.filter(e => e.kind === "subject");
  const reviews = rows.filter(e => e.kind === "review");
  const total = monthProgress(rows);
  const name = budgetMonthName(month);
  const isCurrent = month.starts_on <= today && today <= month.ends_on;
  const canTick = audience === "counselor" && current.viewer === "counselor";

  async function tick(entry: BudgetEntry, chapter: string, done: boolean) {
    setBusy(true); setError("");
    const { data, error: rpcError } = await createPlannerClient().rpc("study_budget_set_chapter", { target_entry: entry.id, target_chapter: chapter, target_done: done });
    setBusy(false);
    if (rpcError || !Array.isArray(data)) { setError("علامت فصل ذخیره نشد؛ صفحه را تازه کن و دوباره امتحان کن."); return; }
    setEntries(previous => previous.map(e => e.id === entry.id ? { ...e, done_chapters: data as string[] } : e));
  }

  return <section className="sb-budget" id="study-budget" aria-labelledby="study-budget-title">
    <div className="sb-heading">
      <div>
        <span className="sb-eyebrow">بودجه‌بندی سالانه</span>
        <h2 id="study-budget-title">{total === null ? `بودجهٔ ${name}` : `${percentText(total)} از بودجهٔ ${name} انجام شده`}</h2>
        <p>{budgetMonthRange(month)}{isCurrent ? " · ماه جاری" : month.ends_on < today ? " · گذشته" : " · آینده"}</p>
      </div>
    </div>
    {months.length > 1 && <div className="sb-months" role="group" aria-label="ماه‌های بودجه">{months.map(m => {
      const value = monthProgress(entries.filter(e => e.month_index === m.index && hasBudgetTargets(e)));
      return <button type="button" key={m.index} aria-pressed={m.index === month.index} onClick={() => setSelected(m.index)}>
        <strong>{budgetMonthName(m)}{m.starts_on <= today && today <= m.ends_on && <span className="sb-current">جاری</span>}</strong>
        <small>{budgetMonthRange(m)}</small>
        {m.starts_on > today ? <small>شروع نشده</small> : value !== null && <small>{percentText(value)} انجام شده</small>}
      </button>;
    })}</div>}
    {total !== null && <div className="sb-total">
      <div><strong>{percentText(total)} از بودجهٔ {name}</strong><span>میانگین پیشرفت درس‌ها و پارت‌های این ماه</span></div>
      <div className="sb-track" role="progressbar" aria-label={`پیشرفت بودجهٔ ${name}`} aria-valuemin={0} aria-valuemax={100} aria-valuenow={Math.round(total * 100)}><i style={{ width: `${total * 100}%` }}/></div>
    </div>}
    {error && <p className="sb-error" role="alert">{error}</p>}
    {subjects.length > 0 && <div className="sb-grid">{subjects.map(e => <EntryCard key={e.id} entry={e} canTick={canTick} onTick={tick} busy={busy}/>)}</div>}
    {reviews.length > 0 && <><h3 className="sb-sub">پارت‌های جمع‌بندی {name}</h3><div className="sb-grid">{reviews.map(e => <EntryCard key={e.id} entry={e} canTick={canTick} onTick={tick} busy={busy}/>)}</div></>}
    <p className="sb-note">{canTick
      ? "ساعت و تست از تیک‌های دانش‌آموز در برنامه‌های هفتگی همین بازه حساب می‌شود. فصل‌ها فقط با علامت شما انجام‌شده حساب می‌شوند."
      : "ساعت و تست از گزارش‌هایی که در برنامهٔ هفتگی ثبت می‌کنی حساب می‌شود. فصل‌ها را مشاورت بعد از بررسی علامت می‌زند."}</p>
  </section>;
}
