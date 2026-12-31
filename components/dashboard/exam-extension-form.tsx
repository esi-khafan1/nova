"use client";

import { useEffect, useState } from "react";
import { cancelExamExtension, cancelExamExtensionInline, setExamExtension, setExamExtensionInline } from "@/app/dashboard/counselor/exams/actions";
import { PersianDatePicker } from "@/components/dashboard/persian-date-picker";
import { PersianTimePicker } from "@/components/dashboard/persian-time-picker";
import { earliestExamSchedule, tehranDateTime, timeAfter, validWindowEnd } from "@/lib/exam-schedule";

type Extension = {
  starts_at: string;
  ends_at: string;
} | null;

function initialSchedule(extension: Extension, bounds: ReturnType<typeof earliestExamSchedule>, now: number) {
  if (extension) {
    const start = tehranDateTime(new Date(extension.starts_at));
    const end = tehranDateTime(new Date(extension.ends_at));
    // A past extension can be replaced, but the editor must never reopen on a
    // day/time that can no longer be selected.
    if (start.date >= bounds.date) {
      return {
        date: start.date,
        start: start.date === bounds.date && start.time < bounds.time ? bounds.time : start.time,
        end: end.time,
      };
    }
  }
  const tomorrow = tehranDateTime(new Date(now + 24 * 60 * 60 * 1000));
  return { date: tomorrow.date, start: "14:00", end: "18:00" };
}

export function ExamExtensionForm({
  examId,
  studentId,
  page,
  extension,
  inline,
}: {
  examId: string;
  studentId: string;
  page: number;
  extension: Extension;
  /** Weekly plan grid (2026-12-31): opens directly and reports back instead of leaving the page. */
  inline?: { onDone: () => void };
}) {
  const [clock, setClock] = useState(() => Date.now());
  const scheduleBounds = earliestExamSchedule(new Date(clock));
  const today = scheduleBounds.today;
  const [initial] = useState(() => initialSchedule(extension, scheduleBounds, clock));
  const [open, setOpen] = useState(Boolean(inline));
  const [pending, setPending] = useState(false);
  const [failed, setFailed] = useState(false);
  const [date, setDate] = useState(initial.date);
  const [startTime, setStartTime] = useState(initial.start);
  const [endTime, setEndTime] = useState(initial.end);

  // Keep an open counselor form aligned with Tehran time, just like the
  // exam-designer schedule controls.
  useEffect(() => {
    const refresh = () => setClock(Date.now());
    const timer = window.setInterval(refresh, 15000);
    window.addEventListener("focus", refresh);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      window.clearInterval(timer);
      window.removeEventListener("focus", refresh);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, []);

  const todayHasTime = scheduleBounds.date === today;

  useEffect(() => {
    if (date === scheduleBounds.date && startTime < scheduleBounds.time) {
      setStartTime(scheduleBounds.time);
    }
  }, [date, startTime, scheduleBounds.date, scheduleBounds.time]);

  useEffect(() => {
    setEndTime(current => validWindowEnd(startTime, current));
  }, [startTime]);

  const changeDate = (nextDate: string) => {
    const bounds = earliestExamSchedule(new Date());
    setClock(Date.now());
    setDate(nextDate);
    if (nextDate === bounds.today && bounds.date === bounds.today) {
      setStartTime(bounds.time);
      setEndTime(current => validWindowEnd(bounds.time, current));
    }
  };

  const changeStart = (value: string) => {
    setStartTime(value);
    setEndTime(current => validWindowEnd(value, current));
  };

  return (
    <div className="exam-extension">
      {!open && (
        <button
          type="button"
          className="button secondary"
          aria-expanded={open}
          onClick={() => setOpen(true)}
        >
          {extension ? "تغییر تمدید آزمون" : "تمدید آزمون"}
        </button>
      )}

      {open && (
        <>
          <form action={inline ? undefined : setExamExtension} className="exam-extension-form" onSubmit={inline ? event => {
            event.preventDefault();
            setPending(true); setFailed(false);
            void setExamExtensionInline(examId, studentId, date, startTime, endTime).then(ok => { setPending(false); if (ok) inline.onDone(); else setFailed(true); });
          } : undefined}>
            <input type="hidden" name="exam_id" value={examId} />
            <input type="hidden" name="student_id" value={studentId} />
            <input type="hidden" name="page" value={page} />
            <label>
              <span>روز تمدید</span>
              <PersianDatePicker
                name="extension_date"
                value={date}
                onChange={changeDate}
                selectionMode="day"
                minDate={scheduleBounds.date}
                todayDate={today}
              />
            </label>
            <label>
              <span>شروع بازه از ساعت</span>
              <PersianTimePicker
                name="extension_start_time"
                value={startTime}
                onChange={changeStart}
                minTime={date === scheduleBounds.date ? scheduleBounds.time : undefined}
                disabled={date === today && !todayHasTime}
              />
            </label>
            <label>
              <span>پایان مهلت شروع</span>
              <PersianTimePicker
                name="extension_end_time"
                value={endTime}
                onChange={setEndTime}
                minTime={timeAfter(startTime, 1) ?? undefined}
                disabled={!timeAfter(startTime, 1)}
              />
            </label>
            <p>دانش‌آموز فقط در این بازه می‌تواند آزمون را شروع کند؛ پس از شروع، کل مدت آزمون را دارد.</p>
            {failed && <p className="portal-alert error" role="alert">ثبت یا لغو تمدید انجام نشد؛ ممکن است دانش‌آموز آزمون را شروع کرده باشد یا بازهٔ انتخاب‌شده معتبر نباشد.</p>}
            <div className="exam-extension-actions">
              <button type="submit" className="button" disabled={pending}>
                {extension ? "ثبت بازهٔ جدید تمدید" : "ثبت تمدید آزمون"}
              </button>
              {extension && (
                <button type={inline ? "button" : "submit"} formAction={inline ? undefined : cancelExamExtension} className="button secondary" disabled={pending} onClick={inline ? () => {
                  setPending(true); setFailed(false);
                  void cancelExamExtensionInline(examId, studentId).then(ok => { setPending(false); if (ok) inline.onDone(); else setFailed(true); });
                } : undefined}>
                  لغو تمدید
                </button>
              )}
            </div>
          </form>
        </>
      )}
    </div>
  );
}
