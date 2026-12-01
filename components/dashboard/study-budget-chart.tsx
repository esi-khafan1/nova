"use client";
import { useEffect, useRef, useState, type KeyboardEvent } from "react";
import { persianMonthNames, persianNumber, persianParts, parseIsoDate } from "@/lib/persian-date";
import { percentText } from "@/lib/study-budget";

export const idealLineLabel = "مسیر هدف";
export type ChartLine = { key: string; label: string; values: number[]; tone: "hours" | "tests" | "overall" };

const colors = { hours: "#1e5faf", tests: "#c65308", overall: "#1e5faf", ideal: "#8a9bb0" };
const fa = (value: number) => persianNumber.format(value);

function dayLabel(iso: string, full: boolean) {
  const p = persianParts(parseIsoDate(iso));
  return full ? `${fa(p.day)} ${persianMonthNames[p.month - 1]}` : fa(p.day);
}

/**
 * Progress line chart across a budget month (inline SVG, no chart library).
 * Time runs right to left like the page. Value k of every series is the end
 * of day k (0 = the month's start); actual lines stop at today, the dashed
 * «مسیر هدف» line runs 0 → 100% over the whole month. Tapping a day (or arrow
 * keys) shows that day's numbers under the chart.
 */
export function BudgetLineChart({ days, lines, ideal, todayIndex, label, compact = false }: {
  days: string[]; lines: ChartLine[]; ideal: number[]; todayIndex: number | null; label: string; compact?: boolean;
}) {
  const box = useRef<HTMLDivElement>(null);
  const [width, setWidth] = useState(compact ? 300 : 640);
  useEffect(() => {
    const element = box.current;
    if (!element) return;
    if (element.clientWidth > 0) setWidth(element.clientWidth);
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(entries => { const w = Math.round(entries[0].contentRect.width); if (w > 0) setWidth(w); });
    observer.observe(element);
    return () => observer.disconnect();
  }, []);
  const n = days.length;
  const shown = Math.max(0, ...lines.map(line => line.values.length - 1));
  const [picked, setPicked] = useState<number | null>(null);
  const selected = Math.min(n, Math.max(1, picked ?? (todayIndex ?? shown) ?? n));
  if (!n || !lines.length) return null;

  const height = compact ? 150 : 190;
  const pad = { top: 18, bottom: 28, right: 40, left: 14 };
  const plotW = Math.max(40, width - pad.left - pad.right);
  const plotH = height - pad.top - pad.bottom;
  const x = (k: number) => width - pad.right - (k / n) * plotW;
  const y = (v: number) => pad.top + (1 - Math.min(1, Math.max(0, v))) * plotH;
  const path = (values: number[]) => values.map((v, k) => `${k ? "L" : "M"}${x(k).toFixed(1)},${y(v).toFixed(1)}`).join("");
  const step = n > 20 ? 7 : n > 10 ? 5 : 2;
  const ticks = [1];
  for (let k = 1 + step; k <= n; k += step) if (n - k >= step / 2) ticks.push(k);
  if (n > 1) ticks.push(n);
  const monthOf = (k: number) => persianParts(parseIsoDate(days[k - 1])).month;

  const readout = (k: number) => {
    const actual = lines.filter(line => k < line.values.length).map(line => `${line.label} ${percentText(line.values[k])}`);
    return `${dayLabel(days[k - 1], true)}: ${actual.length ? actual.join(" · ") : "هنوز به این روز نرسیده‌ایم"} · ${idealLineLabel} ${percentText(ideal[k] ?? 0)}`;
  };
  const onKey = (event: KeyboardEvent<SVGSVGElement>) => {
    if (event.key === "ArrowLeft") { event.preventDefault(); setPicked(Math.min(n, selected + 1)); }
    if (event.key === "ArrowRight") { event.preventDefault(); setPicked(Math.max(1, selected - 1)); }
  };
  const summary = `${label}. ${lines.map(line => `${line.label} تا ${todayIndex !== null ? "امروز" : "پایان ماه"} ${percentText(line.values[line.values.length - 1])}`).join("، ")}؛ ${idealLineLabel} ${percentText(ideal[todayIndex ?? n] ?? 1)}.`;

  return <figure className={`sb-chart${compact ? " sb-chart-compact" : ""}`}>
    <ul className="sb-legend">
      {lines.map(line => <li key={line.key}><i style={{ background: colors[line.tone] }}/>{line.label}</li>)}
      <li><i className="sb-legend-ideal"/>{idealLineLabel}</li>
    </ul>
    <div ref={box} className="sb-chart-box">
      <svg width={width} height={height} viewBox={`0 0 ${width} ${height}`} direction="ltr" role="img" aria-label={summary} tabIndex={0} onKeyDown={onKey}>
        {[0, 0.5, 1].map(v => <g key={v}>
          <line x1={pad.left} x2={width - pad.right} y1={y(v)} y2={y(v)} stroke="#e3ecf7" strokeWidth={1}/>
          <text x={width - pad.right + 6} y={y(v) + 4} fontSize={11} fill="#5a7390" direction="rtl" textAnchor="end">{percentText(v)}</text>
        </g>)}
        {ticks.map((k, i) => <text key={k} x={i === 0 ? x(k) + 6 : x(k)} y={height - 6} fontSize={11} fill="#5a7390" direction="rtl" textAnchor={i === 0 ? "start" : i === ticks.length - 1 && k === n ? "end" : "middle"}>
          {dayLabel(days[k - 1], i === 0 || monthOf(k) !== monthOf(ticks[i - 1]))}
        </text>)}
        {todayIndex !== null && todayIndex > 0 && <g>
          <line x1={x(todayIndex)} x2={x(todayIndex)} y1={pad.top - 6} y2={pad.top + plotH} stroke="#ff7a18" strokeWidth={1.5} strokeDasharray="3 3"/>
          <text x={x(todayIndex)} y={pad.top - 8} fontSize={11} fontWeight={700} fill="#aa4307" direction="rtl" textAnchor="middle">امروز</text>
        </g>}
        {selected !== todayIndex && <line x1={x(selected)} x2={x(selected)} y1={pad.top} y2={pad.top + plotH} stroke="#b9cbe2" strokeWidth={1}/>}
        <path d={path(ideal)} fill="none" stroke={colors.ideal} strokeWidth={2} strokeDasharray="6 5"><title>{idealLineLabel}</title></path>
        {lines.map(line => <g key={line.key}>
          <path d={path(line.values)} fill="none" stroke={colors[line.tone]} strokeWidth={2.5} strokeLinejoin="round" strokeLinecap="round"><title>{line.label}</title></path>
          {line.values.length > 1 && <circle cx={x(line.values.length - 1)} cy={y(line.values[line.values.length - 1])} r={4} fill="#fff" stroke={colors[line.tone]} strokeWidth={2.5}/>}
          {selected < line.values.length && <circle cx={x(selected)} cy={y(line.values[selected])} r={3} fill={colors[line.tone]}/>}
        </g>)}
        {days.map((_, i) => <rect key={i} x={x(i + 1) - plotW / n / 2} y={pad.top} width={plotW / n} height={plotH} fill="transparent" onClick={() => setPicked(i + 1)} style={{ cursor: "pointer" }}>
          <title>{readout(i + 1)}</title>
        </rect>)}
      </svg>
    </div>
    <figcaption aria-live="polite">{readout(selected)}</figcaption>
  </figure>;
}
