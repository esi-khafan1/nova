"use client";
import { useEffect, useState } from "react";
import "@/app/exam-designer.css";
import { archiveLevels } from "@/lib/exam-archive-catalog";
import { loadArchiveTopics } from "@/app/dashboard/exams/actions";

/** Level, subtopic names and a designer-only note for an archived exam. */
export function ArchiveExtraFields({ subject, chapter, initialLevel, initialTopics, initialNote }: {
  subject: string; chapter: string; initialLevel?: string | null; initialTopics?: string[] | null; initialNote?: string | null;
}) {
  const [level, setLevel] = useState(initialLevel ?? "");
  const [topics, setTopics] = useState<string[]>(initialTopics ?? []);
  const [note, setNote] = useState(initialNote ?? "");
  const [options, setOptions] = useState<string[]>([]);
  const [custom, setCustom] = useState("");
  const [loading, setLoading] = useState(false);
  useEffect(() => {
    if (!subject || !chapter) { setOptions([]); return; }
    let live = true; setLoading(true);
    loadArchiveTopics(subject, chapter).then(list => { if (live) setOptions(list); }).catch(() => { if (live) setOptions([]); }).finally(() => { if (live) setLoading(false); });
    return () => { live = false; };
  }, [subject, chapter]);
  const toggle = (title: string) => setTopics(list => list.includes(title) ? list.filter(t => t !== title) : [...list, title].slice(0, 40));
  const addCustom = () => { const value = custom.replace(/\s+/g, " ").trim().slice(0, 120); if (value && !topics.includes(value)) setTopics(list => [...list, value].slice(0, 40)); setCustom(""); };
  const extra = topics.filter(t => !options.includes(t));
  return <>
    <input type="hidden" name="archive_level" value={level} />
    <input type="hidden" name="archive_topics" value={JSON.stringify(topics)} />
    <div className="exam-archive-fields">
      <label>سطح سؤال (اختیاری)<select value={level} onChange={event => setLevel(event.target.value)}><option value="">بدون سطح</option>{archiveLevels.map(l => <option key={l} value={l}>{l}</option>)}</select></label>
    </div>
    <fieldset className="exam-archive-topics">
      <legend>زیرمبحث‌ها (اختیاری)</legend>
      {!chapter ? <p>برای دیدن زیرمبحث‌ها اول فصل را انتخاب کن.</p> : loading ? <p>در حال دریافت زیرمبحث‌ها…</p> : options.length === 0 ? <p>برای این فصل زیرمبحثی ثبت نشده است.</p> : null}
      {(options.length > 0 || extra.length > 0) && <div className="exam-archive-topic-list">
        {[...options, ...extra].map(title => <label key={title} className={topics.includes(title) ? "is-selected" : undefined}><input type="checkbox" checked={topics.includes(title)} onChange={() => toggle(title)} />{title}</label>)}
      </div>}
      <div className="exam-archive-topic-add">
        <input type="text" value={custom} maxLength={120} placeholder="زیرمبحث دیگر" onChange={event => setCustom(event.target.value)} onKeyDown={event => { if (event.key === "Enter") { event.preventDefault(); addCustom(); } }} />
        <button type="button" className="button secondary" onClick={addCustom} disabled={!custom.trim()}>افزودن</button>
      </div>
    </fieldset>
    <label className="exam-archive-note">توضیحات بایگانی (اختیاری؛ فقط در بایگانی برای خودت نمایش داده می‌شود و دانش‌آموز آن را نمی‌بیند)<textarea name="archive_note" value={note} maxLength={3000} rows={3} onChange={event => setNote(event.target.value)} /></label>
  </>;
}
