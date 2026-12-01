"use client";
import { useEffect, useMemo, useState } from "react";
import { createPlannerClient } from "@/lib/planner-api-client";
import { persianNumber } from "@/lib/persian-date";
import {
  budgetMonthDays, budgetMonthName, budgetMonthRange, budgetSubjectLabel, defaultBudgetMonth, elapsedBudgetDays, entryProgress, entrySeries,
  hasBudgetTargets, hoursText, idealBudgetSeries, monthProgress, monthSeries, percentText, visibleBudgetMonths,
  type BudgetEntry, type BudgetMonth, type StudyBudget,
} from "@/lib/study-budget";
import { BudgetLineChart, type ChartLine } from "@/components/dashboard/study-budget-chart";

const fa = (value: number) => persianNumber.format(value);

/** One of the three measures (ساعت / تست / فصل‌ها) as a number; its colour matches its line in the chart. */
function Stat({ label, value, detail, tone }: { label: string; value: number; detail: string; tone: "hours" | "tests" | "chapters" }) {
  return <div className={`sb-stat sb-${tone}`}>
    <span><i aria-hidden="true"/>{label}</span>
    <b>{percentText(value)}</b>
    <small>{detail}</small>
  </div>;
}

/** Chart context shared by every card of the selected month. */
type ChartContext = { month: BudgetMonth; today: string; days: string[]; ideal: number[]; todayIndex: number | null; started: boolean; actualLabel: string };

function EntryCard({ entry, canTick, onTick, busy, chart }: { entry: BudgetEntry; canTick: boolean; onTick: (entry: BudgetEntry, chapter: string, done: boolean) => void; busy: boolean; chart: ChartContext }) {
  const p = entryProgress(entry);
  if (p.overall === null) return null;
  const subject = budgetSubjectLabel(entry.subject, entry.grade);
  const series = chart.started ? entrySeries(entry, chart.month, chart.today) : { hours: null, tests: null };
  const lines: ChartLine[] = [
    ...(series.hours ? [{ key: "hours", label: `${chart.actualLabel} · ساعت`, values: series.hours, tone: "hours" as const }] : []),
    ...(series.tests ? [{ key: "tests", label: `${chart.actualLabel} · تست`, values: series.tests, tone: "tests" as const }] : []),
  ];
  return <article className="sb-card">
    <div className="sb-card-head">
      <h4>{entry.kind === "review" ? entry.title : subject}{entry.kind === "review" && <small>{subject}</small>}</h4>
      <span className="sb-overall">{percentText(p.overall)}<small>کل</small></span>
    </div>
    <div className="sb-stats">
      {p.hours !== null && <Stat tone="hours" label="ساعت" value={p.hours} detail={`${hoursText(entry.actual_minutes)} از ${hoursText(entry.target_minutes)}`}/>}
      {p.tests !== null && <Stat tone="tests" label="تست" value={p.tests} detail={`${fa(entry.actual_tests)} از ${fa(entry.target_tests)} تست`}/>}
      {p.chapters !== null && <Stat tone="chapters" label="فصل‌ها" value={p.chapters} detail={`${fa(p.done)} از ${fa(p.total)} فصل`}/>}
    </div>
    {lines.length > 0 && <BudgetLineChart compact days={chart.days} lines={lines} ideal={chart.ideal} todayIndex={chart.todayIndex}
      label={`نمودار پیشرفت ${entry.kind === "review" ? entry.title : subject} در ${budgetMonthName(chart.month)}`}/>}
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
  const days = budgetMonthDays(month);
  const elapsed = elapsedBudgetDays(month, today);
  const chart: ChartContext = { month, today, days, ideal: idealBudgetSeries(days.length), todayIndex: isCurrent ? elapsed : null,
    started: elapsed > 0, actualLabel: audience === "counselor" ? "پیشرفت دانش‌آموز" : "پیشرفت تو" };
  const overview = chart.started ? monthSeries(rows, month, today) : null;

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
      {overview
        ? <>
          <BudgetLineChart days={days} lines={[{ key: "overall", label: chart.actualLabel, values: overview, tone: "overall" }]} ideal={chart.ideal}
            todayIndex={chart.todayIndex} label={`نمودار پیشرفت روزانهٔ بودجهٔ ${name}`}/>
          <p className="sb-chart-note">خط ماه از ساعت و تست درس‌ها ساخته می‌شود؛ فصل‌ها تاریخ ندارند و فقط در درصد کل بالا حساب شده‌اند.</p>
        </>
        : <div className="sb-track" role="progressbar" aria-label={`پیشرفت بودجهٔ ${name}`} aria-valuemin={0} aria-valuemax={100} aria-valuenow={Math.round(total * 100)}><i style={{ width: `${total * 100}%` }}/></div>}
    </div>}
    {error && <p className="sb-error" role="alert">{error}</p>}
    {subjects.length > 0 && <div className="sb-grid">{subjects.map(e => <EntryCard key={e.id} entry={e} canTick={canTick} onTick={tick} busy={busy} chart={chart}/>)}</div>}
    {reviews.length > 0 && <><h3 className="sb-sub">پارت‌های جمع‌بندی {name}</h3><div className="sb-grid">{reviews.map(e => <EntryCard key={e.id} entry={e} canTick={canTick} onTick={tick} busy={busy} chart={chart}/>)}</div></>}
    <p className="sb-note">{canTick
      ? "ساعت و تست از تیک‌های دانش‌آموز در برنامه‌های هفتگی همین بازه حساب می‌شود. فصل‌ها فقط با علامت شما انجام‌شده حساب می‌شوند."
      : "ساعت و تست از گزارش‌هایی که در برنامهٔ هفتگی ثبت می‌کنی حساب می‌شود. فصل‌ها را مشاورت بعد از بررسی علامت می‌زند."}</p>
  </section>;
}
