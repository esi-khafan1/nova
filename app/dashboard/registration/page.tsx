import { loadClosedCourseFields, loadCourseOffers } from "@/lib/load-course-offers";
import { offersForField } from "@/lib/course-offers";
import { hasConfirmedContact, verifiedMobileForAccount } from "@/lib/phone-auth";
import Link from "next/link";
import { redirect } from "next/navigation";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { getRequestUser } from "@/lib/supabase/request-auth";
import { safeReturnPath } from "@/lib/return-path";
import { parseCourseSelection, courseRegistrationPath, studentCourseCatalogPath } from "@/lib/courses";
import { loadStudentAccount } from "@/lib/load-student-account";
import { RenewalForm } from "@/components/registration/renewal-form";
import { RegistrationForm } from "@/components/registration/registration-form";
import { StudentProfileCompletionNotice } from "@/components/dashboard/student-profile-completion-notice";
import { requiredStudentFieldsIssue, requiredStudentNameIssue } from "@/lib/registration";
import "@/app/registration.css";
export default async function RegistrationPage({ searchParams }: { searchParams: Promise<Record<string,string|string[]|undefined>> }) {
  const params = await searchParams;
  const requested = parseCourseSelection(params);
  const invalidSelection = !requested && ["grade","field","course","months"].some(key => params[key] !== undefined);
  const next = requested ? courseRegistrationPath(requested) : "/dashboard/registration";
  const { user } = await getRequestUser();
  if (!user || !hasConfirmedContact(user)) redirect(`/auth?mode=signup&next=${encodeURIComponent(safeReturnPath(next))}`);
  const { supabase, profile } = await requireProfile(["student"], true);
  if (profile.registration_status === "active" || profile.registration_status === "disabled") {
    // The menu's «تمدید دوره» opens this page without a course; send the student to pick one.
    if (!requested && !invalidSelection) redirect(studentCourseCatalogPath(profile.grade, profile.study_field));
    const offers=await loadCourseOffers();
    return <DashboardShell role="student" name={profile.full_name} hideRenewal><div className="registration-page"><section className="registration-welcome"><h1>تمدید دوره</h1><p>{profile.registration_status === "disabled" ? "درخواست تمدید جداگانه بررسی می‌شود؛ خدمات تا فعال‌سازی دوباره توسط مدیر غیرفعال می‌ماند." : "درخواست تمدید جداگانه بررسی می‌شود و خدمات و ثبت‌نام فعلی تو تغییر نمی‌کند."}</p></section><section className="registration-card">
      {!offers ? <p role="alert">اطلاعات دوره در دسترس نیست؛ لطفاً وجهی واریز نکن.</p> : offers[0].sold_out ? <p role="alert">ظرفیت دوره‌ها تکمیل شده است؛ لطفاً وجهی واریز نکن.</p> : invalidSelection || !requested || !['base','progress'].includes(requested.course) ? <><p>برای تمدید ابتدا دوره را انتخاب کن.</p><Link className="button" href={studentCourseCatalogPath(profile.grade,profile.study_field)}>انتخاب دوره</Link></> : <RenewalForm key={courseRegistrationPath(requested)} selection={requested} offers={offers} studentName={profile.full_name} phone={verifiedMobileForAccount(user)}/>}
    </section></div></DashboardShell>;
  }
  const verifiedPhone = verifiedMobileForAccount(user);
  const account = await loadStudentAccount(supabase,profile,verifiedPhone);
  const existing = account.registration;
  const saved = existing ? parseCourseSelection({grade:existing.grade,field:existing.study_field,course:existing.course_type,months:existing.course_duration_months}) : null;
  const selection = requested ?? saved;
  const [rawOffers, closedFields] = await Promise.all([loadCourseOffers(), loadClosedCourseFields()]);
  const offers = offersForField(rawOffers, closedFields, selection ? selection.field : account.values.study_field);
  const reservation = Boolean(selection && offers?.[0].reservation);
  const soldOut = Boolean(offers?.[0].sold_out);
  const legacy = !invalidSelection && !selection && existing?.receipt_name && !existing.course_type;
  const completionIssue = !account.error ? requiredStudentFieldsIssue({ ...account.values, grade: selection?.grade ?? account.values.grade, study_field: selection ? selection.field : account.values.study_field }, true) : null;
  return <DashboardShell role="student" name={profile.full_name} hideRenewal><div className="registration-page"><section className="registration-welcome"><span>به خانوادهٔ نووا خوش آمدی</span><h1>{!offers ? "وضعیت دوره‌ها در دسترس نیست" : soldOut ? "ظرفیت دوره‌ها تکمیل شده است" : reservation ? "رزرو دوره را کامل کن" : "ثبت‌نام دوره را کامل کن"}</h1><p>{!offers ? "تا مشخص‌شدن وضعیت دوره‌ها لطفاً وجهی واریز نکن." : soldOut ? "ثبت‌نام، رزرو و ارسال فیش فعلاً امکان‌پذیر نیست. لطفاً وجهی واریز نکن." : <>{reservation ? "این دوره در حالت رزرو است. " : ""}اطلاعات و فیش واریزی را ارسال کن. خدمات پولی پس از تأیید فیش و تخصیص مشاور توسط مدیر فعال می‌شوند؛ در این فاصله می‌توانی همهٔ بخش‌های پنل را ببینی.</>}</p><Link href="/dashboard/student">مشاهدهٔ پنل من ←</Link></section>
    {profile.registration_status === "pending" && <section className="registration-pending" role="status"><strong>اطلاعاتت ارسال شده و منتظر بررسی است.</strong>{offers && !soldOut && <p>تا قبل از تأیید می‌توانی اطلاعات یا فیش همین درخواست را اصلاح کنی.</p>}</section>}
    {completionIssue && <StudentProfileCompletionNotice issue={completionIssue} active={false} focusName={Boolean(requiredStudentNameIssue(account.values))} onRegistrationPage={Boolean(!soldOut && offers && !invalidSelection && (selection || legacy))}/>}
    <section id="student-registration-details" className="registration-card">{account.error ? <p role="alert">اطلاعات فعلاً دریافت نشد؛ صفحه را دوباره باز کن.</p> : !offers ? <p role="alert">اطلاعات دوره فعلاً در دسترس نیست؛ صفحه را دوباره باز کن.</p> : soldOut ? <><h2>تکمیل ظرفیت</h2><p>در حال حاضر امکان ثبت‌نام، رزرو و ارسال فیش وجود ندارد. لطفاً وجهی واریز نکن.</p><Link href="/dashboard/student/account">تکمیل عادی اطلاعات حساب ←</Link></> : invalidSelection || (!selection && !legacy) ? <><h2>ابتدا دوره‌ات را انتخاب کن</h2><p>با انتخاب پایه و برای پایه‌های دهم به بعد رشته، ۸ دوره در دو پلن و چهار بازهٔ زمانی برایت نمایش داده می‌شود.</p><Link className="button" href={studentCourseCatalogPath(account.values.grade, account.values.study_field)}>انتخاب دوره</Link><p><Link href="/dashboard/student/account">تکمیل عادی اطلاعات، بدون دوره و فیش ←</Link></p></> : <RegistrationForm offers={offers} key={selection ? courseRegistrationPath(selection) : "legacy"} values={{...account.values,receipt_name:existing?.receipt_name,additional_notes:existing?.additional_notes ?? account.values.additional_notes}} verifiedPhone={verifiedPhone} selection={selection}/>}</section>
  </div></DashboardShell>;
}
