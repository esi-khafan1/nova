"use client";

import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { PersianTimePicker } from "@/components/dashboard/persian-time-picker";
import { earliestExamSchedule, tehranDateTime, timeAfter, validWindowEnd } from "@/lib/exam-schedule";
import { formatPersianFullDate, parseIsoDate } from "@/lib/persian-date";

/** Stored in the box's item extras; migration 291 turns it into an exam extension on publish. */
export type ExamExtensionBox = { examId: string; start: string; end: string; title: string };

type MissedExam = { exam_id: string; title: string; starts_at: string; attempt_id: string | null; can_extend: boolean };

export function readExamExtension(extra: Record<string, unknown> | null | undefined): ExamExtensionBox | null {
  const value = extra?.examExtension;
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const v = value as Record<string, unknown>;
  return typeof v.examId === "string" && typeof v.start === "string" && typeof v.end === "string"
    ? { examId: v.examId, start: v.start, end: v.end, title: typeof v.title === "string" ? v.title : "" }
    : null;
}

export function withExamExtension(extra: Record<string, unknown> | null | undefined, value: ExamExtensionBox | null): Record<string, unknown> | null {
  const next = { ...(extra ?? {}) };
  if (value) next.examExtension = value; else delete next.examExtension;
  return Object.keys(next).length ? next : null;
}

function examLabel(exam: { title: string; starts_at: string }) {
  try {
    return `${exam.title}، ${formatPersianFullDate(parseIsoDate(tehranDateTime(new Date(exam.starts_at)).date))}`;
  } catch {
    return exam.title;
  }
}

const missedCache = new Map<string, Promise<MissedExam[]>>();
function loadMissed(studentId: string) {
  let pending = missedCache.get(studentId);
  if (!pending) {
    pending = (async () => {
      const { data, error } = await createClient().rpc("counselor_student_exam_history", {
        target_student_id: studentId, page_offset: 0, page_size: 40,
      });
      if (error) throw error;
      return ((data ?? []) as MissedExam[]).filter(exam => exam.can_extend && !exam.attempt_id);
    })();
    pending.catch(() => missedCache.delete(studentId));
    missedCache.set(studentId, pending);
  }
  return pending;
}

export function ExamExtensionBoxFields({ studentId, boxDate, extra, onChange }: {
  studentId: string;
  boxDate: string;
  extra: Record<string, unknown> | null | undefined;
  onChange: (extra: Record<string, unknown> | null) => void;
}) {
  const saved = readExamExtension(extra);
  const [mode, setMode] = useState<"new" | "extension">(saved ? "extension" : "new");
  const [missed, setMissed] = useState<MissedExam[] | null>(null);
  const [failed, setFailed] = useState(false);
  const [start, setStart] = useState(saved?.start ?? "14:00");
  const [end, setEnd] = useState(saved?.end ?? "18:00");

  useEffect(() => {
    if (mode !== "extension") return;
    let alive = true;
    setFailed(false);
    loadMissed(studentId).then(rows => { if (alive) setMissed(rows); }).catch(() => { if (alive) setFailed(true); });
    return () => { alive = false; };
  }, [mode, studentId]);

  const bounds = earliestExamSchedule(new Date());
  const minStart = boxDate === bounds.date ? bounds.time : undefined;

  const write = (next: Partial<ExamExtensionBox>) => {
    const current = readExamExtension(extra);
    const examId = next.examId ?? current?.examId ?? "";
    if (!examId) return;
    onChange(withExamExtension(extra, {
      examId,
      title: next.title ?? current?.title ?? "",
      start: next.start ?? start,
      end: next.end ?? end,
    }));
  };

  const options = [...(missed ?? [])];
  if (saved && !options.some(exam => exam.exam_id === saved.examId)) {
    options.unshift({ exam_id: saved.examId, title: saved.title || "آزمون انتخاب‌شده", starts_at: "", attempt_id: null, can_extend: false });
  }

  return <div className="plan-exam-extension">
    <div className="plan-exam-mode" role="group" aria-label="نوع باکس آزمون">
      <button type="button" aria-pressed={mode === "new"} onClick={() => { setMode("new"); if (saved) onChange(withExamExtension(extra, null)); }}>آزمون جدید</button>
      <button type="button" aria-pressed={mode === "extension"} onClick={() => setMode("extension")}>تمدید آزمون قبلی</button>
    </div>
    {mode === "new"
      ? <p className="plan-exam-box-status" role="status">این باکس با روز و درس برای طراح آزمون ارسال می‌شود تا آزمون مناسب آن ساخته شود.</p>
      : <>
        <label>کدوم آزمون؟ فقط آزمون‌هایی که شرکت نکرده
          <select
            value={saved?.examId ?? ""}
            onChange={event => {
              const exam = options.find(row => row.exam_id === event.target.value);
              if (!exam) { onChange(withExamExtension(extra, null)); return; }
              write({ examId: exam.exam_id, title: exam.starts_at ? examLabel(exam) : exam.title });
            }}
            disabled={!failed && missed === null}
          >
            <option value="">انتخاب کن</option>
            {options.map(exam => <option key={exam.exam_id} value={exam.exam_id}>{exam.starts_at ? examLabel(exam) : exam.title}</option>)}
          </select>
        </label>
        {failed && <p className="plan-exam-box-status" role="alert">فهرست آزمون‌ها دریافت نشد؛ دوباره تلاش کن.</p>}
        {!failed && missed !== null && options.length === 0 && <p className="plan-exam-box-status" role="status">این دانش‌آموز آزمونی نداره که شرکت نکرده باشه.</p>}
        <div className="plan-exam-extension-times">
          <label>شروع بازه از ساعت
            <PersianTimePicker name="extension_box_start" value={start} minTime={minStart} onChange={value => {
              const nextEnd = validWindowEnd(value, end);
              setStart(value); setEnd(nextEnd); write({ start: value, end: nextEnd });
            }} />
          </label>
          <label>پایان مهلت شروع
            <PersianTimePicker name="extension_box_end" value={end} minTime={timeAfter(start, 1) ?? undefined} disabled={!timeAfter(start, 1)} onChange={value => { setEnd(value); write({ end: value }); }} />
          </label>
        </div>
        <p className="plan-exam-box-status">همون آزمون با همون سؤال‌ها، همین روز دوباره براش باز می‌شه. طراح کاری لازم نیست بکنه.</p>
      </>}
  </div>;
}
