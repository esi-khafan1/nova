import Link from "next/link";
import type { RenewalStatus } from "@/lib/renewal-status";

export function StudentRenewalPrompt({ status, href }: { status: RenewalStatus | null; href: string }) {
  if (!status || status.state === "ok" || status.state === "renewed") return null;
  if (status.state === "pending") return <aside className="student-renewal-prompt is-pending" role="status">
    <div><strong>درخواست تمدیدت ثبت شده</strong><p>فیش تمدیدت در انتظار بررسی مدیر است؛ برنامه‌ها و خدماتت بدون تغییر ادامه دارد.</p></div>
  </aside>;
  return <aside className="student-renewal-prompt" role="status" aria-label="تمدید دوره">
    <div>
      <strong>وقت تمدید دوره‌ست</strong>
      <p>تا الان {status.plans_since.toLocaleString("fa-IR")} برنامه گرفتی. برای ادامه، دوره را تمدید کن.</p>
      <div className="student-renewal-actions"><Link className="button" href={href}>تمدید دوره</Link></div>
    </div>
  </aside>;
}
