import type { StudyPlan } from "@/lib/student-planning";

export type StudentPlanExam = {
  id: string;
  title: string;
  description: string | null;
  starts_at: string;
  start_window_ends_at: string | null;
  duration_minutes: number;
  extended?: boolean;
  extension_starts_at?: string | null;
  extension_ends_at?: string | null;
};

const tehranDate = new Intl.DateTimeFormat("en-US", {
  timeZone: "Asia/Tehran", year: "numeric", month: "2-digit", day: "2-digit",
});

function planDay(weekStart: string, dayOfWeek: number) {
  const time = Date.parse(`${weekStart}T00:00:00Z`) + dayOfWeek * 86400000;
  return Number.isFinite(time) ? new Date(time).toISOString().slice(0, 10) : "";
}

export function examPlanDay(startsAt: string) {
  const date = new Date(startsAt);
  if (Number.isNaN(date.getTime())) return "";
  const parts = tehranDate.formatToParts(date);
  const part = (type: string) => parts.find(item => item.type === type)?.value ?? "";
  return `${part("year")}-${part("month")}-${part("day")}`;
}

/** A linked counselor box already represents this exam on its original day.
 * An extended exam still needs its own box on the extension day, even when it
 * was originally linked to a counselor exam box. */
export function standalonePlanExams(exams: StudentPlanExam[], plans: StudyPlan[]) {
  const boxes = plans.flatMap(plan => plan.weekly_plan_items
    .filter(item => item.activity_type === "exam" && item.linked_exam_id)
    .map(item => ({ examId: item.linked_exam_id as string, day: planDay(plan.week_start, item.day_of_week) })));
  const linked = new Set(boxes.map(box => box.examId));
  // An «تمدید آزمون قبلی» box (migration 291) already shows the extended exam on its own day.
  const linkedOnDay = new Set(boxes.map(box => `${box.examId}@${box.day}`));
  return exams.filter(exam => {
    const day = examPlanDay(exam.starts_at);
    if (!day) return false;
    return exam.extended ? !linkedOnDay.has(`${exam.id}@${day}`) : !linked.has(exam.id);
  });
}
