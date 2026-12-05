"use client";
import Link from "next/link";
import { useMemo, useState } from "react";

export type DesignerExamRow = { id: string; title: string; statusLabel: string; schedule: string; duration: number; subjects: string[] };

const normalize = (value: string) => value
  .replace(/[يى]/g, "ی").replace(/ك/g, "ک").replace(/[\u200c\u064b-\u065f]/g, "")
  .replace(/\s+/g, " ").trim().toLowerCase();

/** Designer's own exams with a search over the exam title and its booklet subjects. */
export function DesignerExamList({ exams }: { exams: DesignerExamRow[] }) {
  const [query, setQuery] = useState("");
  const indexed = useMemo(() => exams.map(exam => ({ exam, text: normalize([exam.title, ...exam.subjects].join(" ")) })), [exams]);
  const words = normalize(query).split(" ").filter(Boolean);
  const visible = words.length ? indexed.filter(row => words.every(word => row.text.includes(word))).map(row => row.exam) : exams;
  return <>
    <label className="designer-exam-search">جست‌وجو در آزمون‌ها<input type="search" value={query} maxLength={100} onChange={event => setQuery(event.target.value)} placeholder="نام آزمون یا درس، مثلاً زیست‌شناسی" /></label>
    {words.length > 0 && <p aria-live="polite">{visible.length.toLocaleString("fa-IR")} آزمون پیدا شد</p>}
    {visible.length ? <div className="exam-list">{visible.map(e => <article key={e.id}><div><h3>{e.title}</h3><p>{e.statusLabel} · {e.schedule} · {e.duration.toLocaleString("fa-IR")} دقیقه</p>{e.subjects.length > 0 && <p>{e.subjects.join("، ")}</p>}</div><div className="exam-actions"><Link className="button secondary" href={`/dashboard/exam_designer/${e.id}`}>مدیریت آزمون و دانش‌آموزها</Link><Link className="button secondary" href={`/dashboard/exam_designer?copy=${e.id}#exam-builder`}>اختصاص دوباره</Link></div></article>)}</div> : <p>{words.length ? "آزمونی با این جست‌وجو پیدا نشد." : "هنوز آزمونی نساخته‌ای."}</p>}
  </>;
}
