"use client";

import { useMemo, useState } from "react";
import { toPersianDigits } from "@/lib/persian-date";
import { boxLabel, type ExamBox } from "@/lib/exam-boxes";
import { studyFieldLabels, type StudyField } from "@/lib/study-catalog";

function studentClass(box: ExamBox) {
  const parts: string[] = [];
  if (box.grade) parts.push(`پایه ${toPersianDigits(box.grade)}`);
  const field = box.study_field ? studyFieldLabels[box.study_field as StudyField] : undefined;
  if (field) parts.push(field);
  return parts.join(" · ");
}

export function ExamBoxPicker({
  boxes,
  selectedIds,
  onChange,
  examId,
}: {
  boxes: ExamBox[];
  selectedIds: string[];
  onChange: (ids: string[]) => void;
  examId?: string;
}) {
  const [query, setQuery] = useState("");
  const selected = useMemo(() => new Set(selectedIds), [selectedIds]);
  const pending = boxes.filter((box) => !box.linked_exam_id).length;
  const filtered = useMemo(() => {
    const needle = query.trim().toLocaleLowerCase("fa");
    // Boxes still waiting for an exam come first, then this exam's own boxes.
    const rank = (box: ExamBox) => !box.linked_exam_id ? 0 : examId && box.linked_exam_id === examId ? 1 : 2;
    const ordered = boxes.map((box, index) => ({ box, index }))
      .sort((a, b) => rank(a.box) - rank(b.box) || a.index - b.index)
      .map(({ box }) => box);
    if (!needle) return ordered;
    return ordered.filter((box) =>
      `${box.student_name} ${studentClass(box)} ${box.subject} ${box.chapter ?? ""} ${boxLabel(box)}`
        .toLocaleLowerCase("fa")
        .includes(needle),
    );
  }, [boxes, query, examId]);

  const locked = (box: ExamBox) =>
    Boolean(box.linked_exam_id && box.linked_exam_id !== examId && !box.linked_exam_owned);
  const toggle = (box: ExamBox) => {
    if (locked(box)) return;
    onChange(
      selected.has(box.item_id)
        ? selectedIds.filter((id) => id !== box.item_id)
        : [...selectedIds, box.item_id],
    );
  };

  return (
    <section className="exam-box-picker" id="exam-boxes">
      <h3>باکس‌های آزمون برنامه‌ریزی‌شده</h3>
      <p>
        مشاورها فقط باکس‌های «آزمون» را با روز و درس برای تو می‌فرستند؛ آزمون شبیه‌ساز
        ارسال نمی‌شود. باکس‌هایی را انتخاب کن که این آزمون باید در برنامهٔ هفتگی و
        روزانهٔ همان دانش‌آموز باز شود. دانش‌آموزان دیگری را هم می‌توانی از بخش
        «انتخاب دانش‌آموزها» به همین آزمون اضافه کنی.
      </p>
      <p className="exam-box-picker-count" aria-live="polite">
        {toPersianDigits(pending)} باکس بدون آزمون · {toPersianDigits(selected.size)} باکس انتخاب‌شده
      </p>
      {selectedIds.length > 0 && (
        <div className="exam-selected-students" aria-label="باکس‌های انتخاب‌شده">
          {selectedIds.map((id) => boxes.find((box) => box.item_id === id)).filter((box): box is ExamBox => Boolean(box)).map((box) => (
            <button type="button" key={box.item_id} onClick={() => toggle(box)} title="برداشتن این باکس">
              {box.student_name} · {boxLabel(box)} · {box.subject} ×
            </button>
          ))}
        </div>
      )}
      <label className="exam-box-picker-search">
        جست‌وجوی دانش‌آموز، درس یا تاریخ
        <input
          type="search"
          value={query}
          maxLength={100}
          onChange={(event) => setQuery(event.target.value)}
          placeholder="مثلاً زیست‌شناسی یا نام دانش‌آموز…"
        />
      </label>
      <div className="exam-box-picker-list" aria-busy="false">
        {filtered.map((box) => {
          const isLocked = locked(box);
          const isSelected = selected.has(box.item_id);
          const linkedHere = Boolean(examId && box.linked_exam_id === examId);
          return (
            <article
              key={box.item_id}
              className={`exam-box-row${isSelected ? " is-selected" : ""}${isLocked ? " is-locked" : ""}`}
            >
              <label className="exam-box-row-main">
                <input
                  type="checkbox"
                  checked={isSelected}
                  disabled={isLocked}
                  onChange={() => toggle(box)}
                />
                <span className="exam-box-row-info">
                  <strong>{box.student_name}</strong>
                  {studentClass(box) && <span className="exam-box-student-class">{studentClass(box)}</span>}
                  <span>{boxLabel(box)}</span>
                  <span>
                    {box.subject}
                    {box.chapter ? ` · ${box.chapter}` : ""}
                    {` · ${toPersianDigits(box.duration_minutes)} دقیقه`}
                  </span>
                  {box.note && <small className="exam-box-counselor-note">راهنمای مشاور برای طراح: {box.note}</small>}
                  {isLocked && (
                    <small>به آزمون «{box.linked_exam_title || "طراح دیگری"}» متصل است.</small>
                  )}
                  {linkedHere && !isSelected && <small>این باکس به آزمون حاضر متصل است.</small>}
                </span>
              </label>
            </article>
          );
        })}
        {!filtered.length && (
          <p className="exam-box-picker-empty">
            {boxes.length ? "باکسی با این جست‌وجو پیدا نشد." : "فعلاً باکس آزمون تازه‌ای ارسال نشده است."}
          </p>
        )}
      </div>
      {selected.size > 0 && (
        <p className="exam-box-picker-note" role="status">
          دانش‌آموزان این باکس‌ها بدون نیاز به افزودن دستی، از همان جعبهٔ برنامه به
          آزمون دسترسی پیدا می‌کنند.
        </p>
      )}
    </section>
  );
}
