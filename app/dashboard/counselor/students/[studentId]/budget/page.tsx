import Link from "next/link";
import { notFound } from "next/navigation";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { StudyBudgetEditor } from "@/components/dashboard/study-budget-editor";
import { requireProfile } from "@/lib/auth";
import { tehranToday } from "@/lib/student-planning";
import { parseStudyBudget, type BudgetCatalogSubject } from "@/lib/study-budget";

export const dynamic = "force-dynamic";

export default async function CounselorStudentBudget({ params }: { params: Promise<{ studentId: string }> }) {
  const { studentId } = await params;
  const { supabase, profile } = await requireProfile(["counselor"]);
  if (!/^[0-9a-f-]{36}$/i.test(studentId)) notFound();
  const { data: directory, error } = await supabase.rpc("counselor_student_directory").eq("student_id", studentId);
  if (error) throw new Error("Student directory unavailable");
  const student = (directory as { student_id: string; full_name: string; is_selected: boolean }[]).find(s => s.student_id === studentId && s.is_selected);
  if (!student) notFound();
  // Both RPCs check again that this counselor is assigned to the student.
  const [budgetResult, catalogResult] = await Promise.all([
    supabase.rpc("study_budget_get", { target_student: studentId }),
    supabase.rpc("study_budget_catalog", { target_student: studentId }),
  ]);
  const failed = Boolean(budgetResult.error || catalogResult.error);
  const today = tehranToday();
  return <DashboardShell role="counselor" name={profile.full_name}>
    <div className="cp-report-actions"><Link href={`/dashboard/counselor/students/${studentId}#study-budget`}>← گزارش {student.full_name || "دانش‌آموز"}</Link></div>
    {failed
      ? <section className="portal-card portal-alert error" role="alert"><h1>بودجه‌بندی دریافت نشد</h1><p>این خطا به معنی نداشتن بودجه نیست. دوباره صفحه را باز کن.</p></section>
      : <StudyBudgetEditor studentId={studentId} studentName={student.full_name} budget={parseStudyBudget(budgetResult.data)} catalog={(catalogResult.data ?? []) as BudgetCatalogSubject[]} today={today}/>}
  </DashboardShell>;
}
