import { persianMonthNames, persianNumber, persianParts, parseIsoDate } from "@/lib/persian-date";

/** Made-up grade 12 students that new counselors plan for (migration 287). */
export type TrialStudent = { student_id: string; full_name: string; study_field: "mathematics" | "experimental_sciences"; published_week_start: string | null; has_draft: boolean };
export type TrialCounselor = { counselor_id: string; full_name: string; since: string; students: TrialStudent[] };
export type TrialPlanStatus = "published" | "draft" | "none";

const isoDate = /^\d{4}-\d{2}-\d{2}$/;

export function parseTrialCounselors(value: unknown): TrialCounselor[] {
  if (!Array.isArray(value)) throw new Error("Invalid trial counselors");
  return value.map(row => {
    if (!row || typeof row !== "object") throw new Error("Invalid trial counselor");
    const r = row as Record<string, unknown>;
    if (typeof r.counselor_id !== "string" || typeof r.since !== "string") throw new Error("Invalid trial counselor");
    const students = (Array.isArray(r.students) ? r.students : []).map(item => {
      const s = (item ?? {}) as Record<string, unknown>;
      if (typeof s.student_id !== "string" || (s.study_field !== "mathematics" && s.study_field !== "experimental_sciences")) throw new Error("Invalid trial student");
      return { student_id: s.student_id, full_name: typeof s.full_name === "string" ? s.full_name : "", study_field: s.study_field, published_week_start: typeof s.published_week_start === "string" && isoDate.test(s.published_week_start) ? s.published_week_start : null, has_draft: s.has_draft === true } as TrialStudent;
    });
    return { counselor_id: r.counselor_id, full_name: typeof r.full_name === "string" ? r.full_name : "", since: r.since, students };
  });
}

export function trialPlanStatus(student: TrialStudent): TrialPlanStatus {
  return student.published_week_start ? "published" : student.has_draft ? "draft" : "none";
}

export function trialFieldLabel(field: TrialStudent["study_field"]) {
  return field === "mathematics" ? "دوازدهم ریاضی" : "دوازدهم تجربی";
}

export function trialStatusLabel(student: TrialStudent) {
  const status = trialPlanStatus(student);
  if (status === "published") {
    const parts = persianParts(parseIsoDate(student.published_week_start!));
    return `منتشر شد، هفتهٔ ${persianNumber.format(parts.day)} ${persianMonthNames[parts.month - 1]}`;
  }
  return status === "draft" ? "پیش‌نویس، هنوز منتشر نکرده" : "هنوز برنامه‌ای نساخته";
}
