"use client";

import { useRef, useState, type PointerEvent } from "react";
import { toPersianDigits } from "@/lib/persian-date";
import { splitWakeMinutes, joinWakeMinutes, dialValue } from "@/lib/wake-time";

/** Daily wake-time card (migration 288): analog dial, hour first, then minute in 5-minute steps. */
export function WakeClockCard({ initialMinutes, onSave }: { initialMinutes: number; onSave: (minutes: number) => Promise<boolean> }) {
  const start = splitWakeMinutes(initialMinutes);
  const [hour, setHour] = useState(start.hour);
  const [minute, setMinute] = useState(start.minute);
  const [pm, setPm] = useState(start.pm);
  const [mode, setMode] = useState<"hour" | "minute">("hour");
  const [saving, setSaving] = useState(false);
  const dragging = useRef(false);
  const svgRef = useRef<SVGSVGElement>(null);

  function pick(event: PointerEvent<SVGSVGElement>) {
    const box = svgRef.current?.getBoundingClientRect();
    if (!box) return;
    const value = dialValue(event.clientX - (box.left + box.width / 2), event.clientY - (box.top + box.height / 2), mode);
    if (mode === "hour") setHour(value); else setMinute(value);
  }
  const labels = mode === "hour" ? Array.from({ length: 12 }, (_, i) => i + 1) : Array.from({ length: 12 }, (_, i) => i * 5);
  const selected = mode === "hour" ? hour : minute;
  const hourAngle = ((hour % 12) + minute / 60) * 30;
  const minuteAngle = minute * 6;
  const hand = (angle: number, length: number) => ({ x2: 140 + Math.sin(angle * Math.PI / 180) * length, y2: 140 - Math.cos(angle * Math.PI / 180) * length });

  async function save() {
    setSaving(true);
    const ok = await onSave(joinWakeMinutes(hour, minute, pm));
    if (!ok) setSaving(false);
  }

  return <section className="wake-card" aria-labelledby="wake-card-title">
    <h3 id="wake-card-title">امروز ساعت چند بیدار شدی؟</h3>
    <p className="wake-sub">ساعت رو روی صفحه بچرخون یا روی عدد بزن.</p>
    <div className="wake-readout" dir="ltr">
      <button type="button" className={mode === "hour" ? "on" : ""} onClick={() => setMode("hour")}>{toPersianDigits(hour)}</button>
      <span>:</span>
      <button type="button" className={mode === "minute" ? "on" : ""} onClick={() => setMode("minute")}>{toPersianDigits(minute, 2)}</button>
    </div>
    <div className="wake-ampm">
      <button type="button" className={!pm ? "on" : ""} aria-pressed={!pm} onClick={() => setPm(false)}>صبح</button>
      <button type="button" className={pm ? "on" : ""} aria-pressed={pm} onClick={() => setPm(true)}>بعدازظهر</button>
    </div>
    <svg ref={svgRef} className="wake-dial" viewBox="0 0 280 280" role="img" aria-label={`${toPersianDigits(hour)}:${toPersianDigits(minute, 2)}`}
      onPointerDown={event => { dragging.current = true; event.currentTarget.setPointerCapture(event.pointerId); pick(event); }}
      onPointerMove={event => { if (dragging.current) pick(event); }}
      onPointerUp={() => { if (dragging.current && mode === "hour") setMode("minute"); dragging.current = false; }}
      onPointerCancel={() => { dragging.current = false; }}>
      <circle cx="140" cy="140" r="136" className="wake-face"/>
      {Array.from({ length: 12 }, (_, i) => { const a = i * 30 * Math.PI / 180; return <line key={i} className="wake-tick" x1={140 + Math.sin(a) * 82} y1={140 - Math.cos(a) * 82} x2={140 + Math.sin(a) * 90} y2={140 - Math.cos(a) * 90}/>; })}
      {labels.map((label, i) => {
        const a = (mode === "hour" ? label : i * 5) * (mode === "hour" ? 30 : 6) * Math.PI / 180;
        const x = 140 + Math.sin(a) * 112; const y = 140 - Math.cos(a) * 112; const on = label === selected;
        return <g key={label}>{on && <circle cx={x} cy={y} r="17" className="wake-pick"/>}<text x={x} y={y} className={on ? "wake-num on" : "wake-num"} textAnchor="middle" dominantBaseline="central">{toPersianDigits(label, mode === "minute" ? 2 : 0)}</text></g>;
      })}
      <line x1="140" y1="140" {...hand(hourAngle, 58)} className="wake-hand-hour"/>
      <line x1="140" y1="140" {...hand(minuteAngle, 88)} className="wake-hand-minute"/>
      <circle cx="140" cy="140" r="7" className="wake-center"/>
    </svg>
    <p className="wake-hint">اول ساعت، بعد دقیقه، هر ۵ دقیقه</p>
    <button type="button" className="wake-save" disabled={saving} onClick={save}>ثبت ساعت بیداری</button>
  </section>;
}
