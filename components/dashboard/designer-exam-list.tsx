"use client";
import Link from "next/link";
import { useMemo, useState } from "react";
import { SearchCombobox } from "@/components/dashboard/search-combobox";

export type DesignerExamTag = { subject: string | null; chapter: string | null };
export type DesignerExamRow = { id: string; title: string; status: string; statusLabel: string; schedule: string; duration: number; subjects: string[]; description: string | null; archiveNote?: string | null; level?: string | null; topics?: string[]; tags: DesignerExamTag[] };

const normalize = (value: string) => value
  .replace(/[يى]/g, "ی").replace(/ك/g, "ک").replace(/[\u200c\u064b-\u065f]/g, "")
  .replace(/\s+/g, " ").trim().toLowerCase();

const PAGE_SIZE = 10;
const sortFa = (values: string[]) => values.sort((a, b) => a.localeCompare(b, "fa"));

/** Designer's own exams (published and archived) with search and subject/chapter filters. */
export function DesignerExamList({ exams, onPick, pickingId }: { exams: DesignerExamRow[]; onPick?: (id: string) => void; pickingId?: string | null }) {
  const [query, setQuery] = useState("");
  const [subject, setSubject] = useState("");
  const [chapter, setChapter] = useState("");
  const [level, setLevel] = useState("");
  const [topic, setTopic] = useState("");
  const [page, setPage] = useState(0);
  const indexed = useMemo(() => exams.map(exam => ({ exam, text: normalize([exam.title, exam.archiveNote || exam.description || "", exam.level ?? "", ...(exam.topics ?? []), ...exam.subjects, ...exam.tags.flatMap(t => [t.subject ?? "", t.chapter ?? ""])].join(" ")) })), [exams]);
  const subjectOptions = useMemo(() => sortFa([...new Set(exams.flatMap(e => e.tags.map(t => t.subject).filter((v): v is string => Boolean(v))))]), [exams]);
  const chapterOptions = useMemo(() => sortFa([...new Set(exams.flatMap(e => e.tags.filter(t => !subject || t.subject === subject).map(t => t.chapter).filter((v): v is string => Boolean(v))))]), [exams, subject]);
  const levelOptions = useMemo(() => ["آسان", "متوسط", "سخت"].filter(l => exams.some(e => e.level === l)), [exams]);
  const topicOptions = useMemo(() => sortFa([...new Set(exams.filter(e => (!subject || e.tags.some(t => t.subject === subject)) && (!chapter || e.tags.some(t => t.chapter === chapter))).flatMap(e => e.topics ?? []))]), [exams, subject, chapter]);
  const words = normalize(query).split(" ").filter(Boolean);
  const matches = indexed.filter(row =>
    (!subject || row.exam.tags.some(t => t.subject === subject)) &&
    (!chapter || row.exam.tags.some(t => t.chapter === chapter && (!subject || t.subject === subject))) &&
    (!level || row.exam.level === level) &&
    (!topic || (row.exam.topics ?? []).includes(topic)) &&
    words.every(word => row.text.includes(word))).map(row => row.exam);
  const filtering = words.length > 0 || Boolean(subject) || Boolean(chapter) || Boolean(level) || Boolean(topic);
  const hasExtra = levelOptions.length > 0 || topicOptions.length > 0 || Boolean(level) || Boolean(topic);
  const pageCount = Math.max(1, Math.ceil(matches.length / PAGE_SIZE));
  const current = Math.min(page, pageCount - 1);
  const visible = matches.slice(current * PAGE_SIZE, (current + 1) * PAGE_SIZE);
  return <>
    <div className={`designer-exam-filters${hasExtra ? " has-extra" : ""}`}>
      <label className="designer-exam-search">جست‌وجو در آزمون‌ها<input type="search" value={query} maxLength={100} onChange={event => { setQuery(event.target.value); setPage(0); }} placeholder="درس، فصل یا توضیحات، مثلاً زیست‌شناسی" /></label>
      <SearchCombobox label="درس" value={subject} options={subjectOptions} emptyLabel="همهٔ درس‌ها" onChange={value => { setSubject(value); setChapter(""); setTopic(""); setPage(0); }} />
      <SearchCombobox label="فصل" value={chapter} options={chapterOptions} emptyLabel="همهٔ فصل‌ها" onChange={value => { setChapter(value); setTopic(""); setPage(0); }} />
      {hasExtra && <SearchCombobox label="سطح" value={level} options={levelOptions} emptyLabel="همهٔ سطح‌ها" onChange={value => { setLevel(value); setPage(0); }} />}
      {hasExtra && <SearchCombobox label="زیرمبحث" value={topic} options={topicOptions} emptyLabel="همهٔ زیرمبحث‌ها" onChange={value => { setTopic(value); setPage(0); }} />}
    </div>
    {filtering && <p aria-live="polite">{matches.length.toLocaleString("fa-IR")} آزمون پیدا شد</p>}
    {visible.length ? <div className="exam-list">{visible.map(e => {
      const pairs = [...new Set(e.tags.filter(t => t.subject).map(t => [t.subject, t.chapter].filter(Boolean).join(" · ")))];
      return <article key={e.id}><div>
        <h3>{pairs.length > 0 ? pairs.join("، ") : e.subjects.length > 0 ? e.subjects.join("، ") : e.title}</h3>
        <p>{e.statusLabel}{e.status === "archived" ? "" : ` · ${e.schedule}`} · {e.duration.toLocaleString("fa-IR")} دقیقه</p>
        {(e.level || (e.topics ?? []).length > 0) && <div className="designer-exam-meta">
          {e.level && <div><span className="designer-exam-meta-label">سطح سؤال</span><span className="designer-exam-chip is-level">{e.level}</span></div>}
          {(e.topics ?? []).length > 0 && <div><span className="designer-exam-meta-label">زیرمبحث‌ها</span>{(e.topics ?? []).map(t => <span key={t} className="designer-exam-chip">{t}</span>)}</div>}
        </div>}
        {(e.archiveNote || e.description) && <p>توضیحات: {e.archiveNote || e.description}</p>}
      </div><div className="exam-actions">
        <Link className="button secondary" href={`/dashboard/exam_designer/${e.id}`}>{e.status === "archived" ? "ویرایش آزمون" : "مدیریت آزمون و دانش‌آموزها"}</Link>
        {onPick
          ? <button type="button" className="button secondary" disabled={pickingId === e.id} onClick={() => onPick(e.id)}>{pickingId === e.id ? "در حال بارگذاری…" : "اختصاص دوباره"}</button>
          : <Link className="button secondary" href={`/dashboard/exam_designer?copy=${e.id}#exam-builder`}>اختصاص دوباره</Link>}
      </div></article>;
    })}</div> : <p>{filtering ? "آزمونی با این فیلتر پیدا نشد." : "هنوز آزمونی نساخته‌ای."}</p>}
    {pageCount > 1 && <nav className="designer-exam-pages" aria-label="صفحه‌های آزمون">
      <button type="button" className="button secondary" disabled={current === 0} onClick={() => setPage(current - 1)}>قبلی</button>
      <span>صفحهٔ {(current + 1).toLocaleString("fa-IR")} از {pageCount.toLocaleString("fa-IR")}</span>
      <button type="button" className="button secondary" disabled={current >= pageCount - 1} onClick={() => setPage(current + 1)}>بعدی</button>
    </nav>}
  </>;
}
