import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { formatTehranPersianDay } from "@/lib/persian-date";
import { parseTrialCounselors, trialFieldLabel, trialPlanStatus, trialStatusLabel } from "@/lib/trial-counselors";
import "./trial-plans.css";

export default async function TrialPlansPage() {
  const { supabase, profile } = await requireProfile(["admin"]);
  const [{ data, error }, { data: supers }] = await Promise.all([supabase.rpc("admin_trial_counselors"), supabase.rpc("admin_list_super_admins")]);
  if (error) throw new Error("Unable to load trial counselors");
  const isSuper = ((supers ?? []) as { user_id: string }[]).some(row => row.user_id === profile.id);
  const counselors = parseTrialCounselors(data);
  return <DashboardShell role="admin" name={profile.full_name} isSuperAdmin={isSuper}>
    <section className="trial-plans">
      <h1>برنامهٔ مشاورهای تازه</h1>
      <p className="trial-lead">مشاورهایی که هنوز دانش‌آموز واقعی ندارن، با دو دانش‌آموز فرضی دوازدهم، یکی ریاضی و یکی تجربی.</p>
      {counselors.map(counselor => <article className="trial-counselor" key={counselor.counselor_id}>
        <h2>{counselor.full_name}</h2>
        <p className="trial-since">عضو از {formatTehranPersianDay(counselor.since)}</p>
        {counselor.students.map(student => {
          const status = trialPlanStatus(student);
          return <div className="trial-student" key={student.student_id}>
            <div className="trial-student-name"><strong>{student.full_name}</strong><span>{trialFieldLabel(student.study_field)}</span></div>
            <span className={`trial-status trial-status-${status}`}>{trialStatusLabel(student)}</span>
            {status !== "none" && <Link className="trial-open" href={`/dashboard/admin/trial-plans/${student.student_id}?kind=${status}`}>{status === "published" ? "دیدن برنامه" : "دیدن پیش‌نویس"}</Link>}
          </div>;
        })}
      </article>)}
      <p className="trial-note">وقتی اولین دانش‌آموز واقعی به مشاور وصل بشه، این دو نفر از پنل مشاور و این لیست پنهان می‌شن.</p>
    </section>
  </DashboardShell>;
}
