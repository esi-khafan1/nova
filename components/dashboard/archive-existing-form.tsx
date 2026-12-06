"use client";
import { useState } from "react";
import { SearchCombobox } from "@/components/dashboard/search-combobox";
import { ArchiveExtraFields } from "@/components/dashboard/archive-extra-fields";
import { archiveChapters, archiveSubjects } from "@/lib/exam-archive-catalog";
import { archiveExistingExam } from "@/app/dashboard/exams/actions";

/** Save a copy of an existing exam to the archive; the exam, its students and results stay as they are. */
export function ArchiveExistingForm({ examId, initialSubject, initialChapter }: { examId: string; initialSubject?: string | null; initialChapter?: string | null }) {
  const [subject, setSubject] = useState(initialSubject && archiveSubjects.includes(initialSubject) ? initialSubject : "");
  const [chapter, setChapter] = useState(initialChapter ?? "");
  const [attempted, setAttempted] = useState(false);
  const [pending, setPending] = useState(false);
  const chapterOptions = [...new Set([...(chapter ? [chapter] : []), ...archiveChapters(subject)])];
  return <form action={archiveExistingExam} className="exam-archive-box" id="exam-archive-copy" aria-labelledby="exam-archive-copy-title"
    onSubmit={event => { if (!subject.trim()) { event.preventDefault(); setAttempted(true); return; } setPending(true); }}>
    <input type="hidden" name="source_exam_id" value={examId} />
    <h3 id="exam-archive-copy-title">ذخیره در بایگانی</h3>
    <p>یک نسخه از دفترچه‌ها، کلیدها و پاسخنامه‌ها در بایگانی ذخیره می‌شود؛ خود این آزمون، دانش‌آموزها و نتایجش تغییری نمی‌کنند.</p>
    <div className="exam-archive-fields">
      <SearchCombobox label="درس" name="archive_subject" value={subject} options={archiveSubjects} onChange={value => { setSubject(value); if (value !== subject) setChapter(""); }} placeholder="جست‌وجو و انتخاب درس" />
      <SearchCombobox label="فصل (اختیاری)" name="archive_chapter" value={chapter} options={chapterOptions} onChange={setChapter} placeholder={subject ? "جست‌وجو و انتخاب فصل" : "اول درس را انتخاب کن"} emptyLabel="بدون فصل" disabled={!subject} />
    </div>
    <ArchiveExtraFields subject={subject} chapter={chapter} />
    {attempted && !subject.trim() && <p className="exam-archive-error" role="alert">درس آزمون را انتخاب کن.</p>}
    <button className="button secondary" disabled={pending}>{pending ? "در حال ذخیره…" : "ذخیره در بایگانی"}</button>
  </form>;
}
