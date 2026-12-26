import { notFound } from "next/navigation";
import { requireProfile } from "@/lib/auth";
import { PrintWeeklyPlan, type PrintablePlan, type PrintableWeekDetails } from "@/components/dashboard/print-weekly-plan";
import type { StudyField } from "@/lib/study-catalog";

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Read-only view of a trial student's plan for the admin (migration 287). */
export default async function TrialPlanPage({ params, searchParams }: { params: Promise<{ studentId: string }>; searchParams: Promise<Record<string, string | undefined>> }) {
  const [{ studentId }, query] = await Promise.all([params, searchParams]);
  const kind = query.kind === "draft" ? "draft" : "published";
  if (!uuid.test(studentId)) notFound();
  const { supabase } = await requireProfile(["admin"]);
  const { data, error } = await supabase.rpc("admin_trial_plan", { target_student: studentId, target_kind: kind });
  if (error) { if (error.code === "42501") notFound(); throw new Error("Unable to load trial plan"); }
  if (!data || typeof data !== "object") notFound();
  const result = data as { student: { full_name: string; grade: number | null; study_field: StudyField | null }; counselor_name: string | null; plan: PrintablePlan; week: Record<string, unknown> | null };
  const weekDetails: PrintableWeekDetails = {};
  for (const key of ["goal", "wakeTime", "sleepTime", "mobileLimit"] as const) if (typeof result.week?.[key] === "string") weekDetails[key] = result.week[key] as string;
  return <PrintWeeklyPlan plan={result.plan} student={result.student} counselorName={result.counselor_name ?? ""} backHref="/dashboard/admin/trial-plans" weekDetails={weekDetails}/>;
}
