"use client";

import { useEffect, useState } from "react";
import { createPlannerClient } from "@/lib/planner-api-client";
import { formatPersianWeekday, parseIsoDate, persianMonthNames, persianNumber, persianParts, toPersianDigits } from "@/lib/persian-date";
import { tehranToday } from "@/lib/student-planning";
import { isWakeMinutes, lastSevenDays } from "@/lib/wake-time";

/** Student's recorded wake times for the last 7 days (migration 288), shown to the assigned counselor. */
export function CounselorWakeStrip({ studentId }: { studentId: string }) {
  const [times, setTimes] = useState<Map<string, number> | null>(null);
  useEffect(() => {
    let alive = true;
    createPlannerClient().rpc("counselor_student_wake_times", { target_student_id: studentId }).then(({ data, error }) => {
      if (!alive || error || !Array.isArray(data)) return;
      const map = new Map<string, number>();
      for (const row of data as { wake_day?: unknown; wake_minutes?: unknown }[]) if (typeof row.wake_day === "string" && isWakeMinutes(row.wake_minutes)) map.set(row.wake_day, row.wake_minutes);
      setTimes(map);
    });
    return () => { alive = false; };
  }, [studentId]);
  if (!times) return null;
  return <section className="wake-strip" aria-label="بیداری ثبت‌شدهٔ دانش‌آموز">
    <h4>بیداری ثبت‌شدهٔ دانش‌آموز، ۷ روز اخیر</h4>
    <p>ساعتی که خودش تو برنامهٔ امروز من زده. خط تیره یعنی اون روز ثبت نکرده.</p>
    <div className="wake-strip-days">
      {lastSevenDays(tehranToday()).map(day => {
        const date = parseIsoDate(day); const parts = persianParts(date); const minutes = times.get(day);
        return <div className="wake-strip-day" key={day}>
          <span>{formatPersianWeekday(date)} {persianNumber.format(parts.day)} {persianMonthNames[parts.month - 1]}</span>
          <strong dir="ltr" className={minutes === undefined ? "empty" : ""}>{minutes === undefined ? "—" : `${toPersianDigits(Math.floor(minutes / 60))}:${toPersianDigits(minutes % 60, 2)}`}</strong>
        </div>;
      })}
    </div>
  </section>;
}
