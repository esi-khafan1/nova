import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { toPersianDigits } from "@/lib/persian-date";
import { studyFieldLabels, type StudyField } from "@/lib/study-catalog";

export const dynamic = "force-dynamic";

type Student = { student_id: string; full_name: string; grade: number | null; study_field: StudyField | null; is_selected: boolean };

/** Menu entry for the annual budget (Sahar 2026-12-31): pick a student, open the existing budget page. */
export default async function CounselorBudgetPicker() {
  const { supabase, profile } = await requireProfile(["counselor"]);
  const { data, error } = await supabase.rpc("counselor_student_directory");
  const students = ((data ?? []) as Student[]).filter(student => student.is_selected);
  return <DashboardShell role="counselor" name={profile.full_name}>
    <section className="portal-heading"><div><h1>بودجه‌بندی سالانه</h1><p>دانش‌آموز را انتخاب کن تا بودجه‌بندی او باز شود.</p></div></section>
    {error ? <p className="portal-alert error" role="alert">فهرست دانش‌آموزان دریافت نشد؛ دوباره تلاش کن.</p>
      : students.length ? <div className="budget-student-list">
        {students.map(student => <article key={student.student_id} className="budget-student-row">
          <div>
            <strong>{student.full_name || "دانش‌آموز نووا"}</strong>
            <span>{[student.grade ? `پایه ${toPersianDigits(student.grade)}` : "", student.study_field ? studyFieldLabels[student.study_field] ?? "" : ""].filter(Boolean).join(" · ")}</span>
          </div>
          <Link className="button secondary" href={`/dashboard/counselor/students/${student.student_id}/budget`}>باز کردن</Link>
        </article>)}
      </div>
      : <p className="portal-empty">هنوز دانش‌آموزی تحت مشاورهٔ شما نیست.</p>}
  </DashboardShell>;
}
