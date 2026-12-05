"use client";
import Link from "next/link";
import { useMemo, useState } from "react";

export type DesignerExamRow = { id: string; title: string; statusLabel: string; schedule: string; duration: number; subjects: string[] };

const normalize = (value: string) => value
  .replace(/[يى]/g, "ی").replace(/ك/g, "ک").replace(/[\u200c\u064b-\u065f]/g, "")
  .replace(/\s+/g, " ").trim().toLowerCase();

const PAGE_SIZE = 10;

/** Designer's own exams with a search over the exam title and its booklet subjects. */
export function DesignerExamList({ exams }: { exams: DesignerExamRow[] }) {
  const [query, setQuery] = useState("");
  const [page, setPage] = useState(0);
  const indexed = useMemo(() => exams.map(exam => ({ exam, text: normalize([exam.title, ...exam.subjects].join(" ")) })), [exams]);
  const words = normalize(query).split(" ").filter(Boolean);
  const matches = words.length ? indexed.filter(row => words.every(word => row.text.includes(word))).map(row => row.exam) : exams;
  const pageCount = Math.max(1, Math.ceil(matches.length / PAGE_SIZE));
  const current = Math.min(page, pageCount - 1);
  const visible = matches.slice(current * PAGE_SIZE, (current + 1) * PAGE_SIZE);
  return <>
    <label className="designer-exam-search">جست‌وجو در آزمون‌ها<input type="search" value={query} maxLength={100} onChange={event => { setQuery(event.target.value); setPage(0); }} placeholder="نام آزمون یا درس، مثلاً زیست‌شناسی" /></label>
    {words.length > 0 && <p aria-live="polite">{matches.length.toLocaleString("fa-IR")} آزمون پیدا شد</p>}
    {visible.length ? <div className="exam-list">{visible.map(e => <article key={e.id}><div><h3>{e.title}</h3><p>{e.statusLabel} · {e.schedule} · {e.duration.toLocaleString("fa-IR")} دقیقه</p>{e.subjects.length > 0 && <p>{e.subjects.join("، ")}</p>}</div><div className="exam-actions"><Link className="button secondary" href={`/dashboard/exam_designer/${e.id}`}>مدیریت آزمون و دانش‌آموزها</Link><Link className="button secondary" href={`/dashboard/exam_designer?copy=${e.id}#exam-builder`}>اختصاص دوباره</Link></div></article>)}</div> : <p>{words.length ? "آزمونی با این جست‌وجو پیدا نشد." : "هنوز آزمونی نساخته‌ای."}</p>}
    {pageCount > 1 && <nav className="designer-exam-pages" aria-label="صفحه‌های آزمون">
      <button type="button" className="button secondary" disabled={current === 0} onClick={() => setPage(current - 1)}>قبلی</button>
      <span>صفحهٔ {(current + 1).toLocaleString("fa-IR")} از {pageCount.toLocaleString("fa-IR")}</span>
      <button type="button" className="button secondary" disabled={current >= pageCount - 1} onClick={() => setPage(current + 1)}>بعدی</button>
    </nav>}
  </>;
}
