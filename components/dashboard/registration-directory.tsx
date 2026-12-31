import { formatPersianWeekRange, formatTehranPersianDay } from "@/lib/persian-date";
import Link from "next/link";
import { requireProfile } from "@/lib/auth";
import { loadRegistrationPage, parseRegistrationPage, registrationPageNumbers } from "@/lib/registration-pagination";
import { isPendingUnassignedReceipt, provinces, registrationLabels } from "@/lib/registration";
import { courseTypeLabel, courseDurationLabel } from "@/lib/courses";
import { studyFieldLabels } from "@/lib/study-catalog";
import {
  activateStudent,
  assignCounselor,
  uploadStudentReceipt,
  disableStudent,
  resumeStudent,
  changeStudentCounselor,
  changeStudentCourse,
  continueStudentPlanServiceReview,
  approveRenewalAndContinue,
  uploadRenewalReceipt,
  setRenewalFollowup,
} from "@/app/dashboard/admin/registrations/actions";
import { renewalFollowupFilterLabels, renewalFollowupFilters, renewalFollowupLabels, renewalFollowupStatuses, type RenewalFollowupFilter } from "@/lib/renewal-followup";
import { ActivationSubmitButton } from "@/components/dashboard/activation-submit-button";
import { AdminFinalCoursePicker } from "@/components/dashboard/admin-final-course-picker";
import { CourseChangeSubmitButton } from "@/components/dashboard/course-change-submit-button";
import { RequiredFieldsForm } from "@/components/dashboard/required-fields-form";
import { RegistrationManagementButton } from "@/components/dashboard/registration-management-button";
import { ReviewRow } from "@/components/dashboard/review-row";
import "@/app/registration.css";

export async function RegistrationDirectory({
  audience, province, reviewOnly = false, search = "", pageParam, followup,
}: {
  audience: "admin"; province?: string; reviewOnly?: boolean; search?: string; pageParam?: string; followup?: RenewalFollowupFilter;
}) {
  const { supabase } = await requireProfile(["admin"]);
  let directory: Awaited<ReturnType<typeof loadRegistrationPage>>;
  let counselors: { id: string; full_name: string }[] = [];
  type PendingRenewal = { id: string; student_id: string; payable_price: number; discount_percent: number; created_at: string };
  const renewals = new Map<string, PendingRenewal>();
  let renewalsFailed = false;
  try {
    const [page, counselorResult] = await Promise.all([
      loadRegistrationPage(supabase, {search, province, reviewOnly, page: parseRegistrationPage(pageParam), followup}),
      supabase.from("profiles").select("id,full_name,counselor_profiles!inner(approval_status)")
        .eq("role","counselor").eq("counselor_profiles.approval_status","approved").order("full_name"),
    ]);
    directory = page;
    if (reviewOnly) {
      const { data: renewalData, error: renewalError } = await supabase.rpc("admin_list_student_renewals");
      if (renewalError || !Array.isArray(renewalData)) renewalsFailed = true;
      else for (const r of renewalData as PendingRenewal[]) renewals.set(r.student_id, r);
    }
    if (counselorResult.error) return <p className="portal-alert error" role="alert">فهرست مشاورها دریافت نشد؛ برای جلوگیری از تخصیص ناقص، دوباره تلاش کن.</p>;
    counselors = (counselorResult.data ?? []) as {id:string; full_name:string}[];
  } catch {
    return <p className="portal-alert error" role="alert">وضعیت ثبت‌نام دریافت نشد. دوباره تلاش کن.</p>;
  }

  const {rows, total, waiting, assigned, unassigned, review_count: reviewCount, page, pages, followup_counts: followupCounts} = directory;
  function hrefFor(options: {page?: number; review?: boolean; followup?: RenewalFollowupFilter | null}) {
    const params = new URLSearchParams();
    if (province) params.set("province", province);
    if (search) params.set("q", search);
    if (options.review ?? reviewOnly) params.set("review", "continuation");
    const followupValue = options.followup === undefined ? followup : options.followup ?? undefined;
    if ((options.review ?? reviewOnly) && followupValue) params.set("followup", followupValue);
    if (options.page && options.page > 1) params.set("page", String(options.page));
    return `/dashboard/admin/registrations${params.size ? `?${params}` : ""}`;
  }
  const reviewHref = hrefFor({review: !reviewOnly, followup: null});
  const directoryContext = <>
    <input type="hidden" name="directory_search" value={search} />
    <input type="hidden" name="directory_province" value={province ?? ""} />
    <input type="hidden" name="directory_review" value={reviewOnly ? "continuation" : ""} />
    <input type="hidden" name="directory_page" value={page} />
    <input type="hidden" name="directory_followup" value={followup ?? ""} />
  </>;

  return (
    <section className="portal-card registration-directory">
      <div className="portal-card-title">
        <div>
          <h2>ثبت‌نام، فیش و تخصیص مشاور</h2>
          <p>
            اول فیش‌های ارسال‌شدهٔ منتظر بررسی و بدون مشاور نمایش داده می‌شوند؛ سپس حساب‌های بدون فیش. ارسال فیش به‌تنهایی به معنی تأیید پرداخت نیست.
          </p>
        </div>
        <div className="registration-directory-actions">
          <Link
            className={`button ${reviewOnly || reviewCount ? "registration-review-button" : "button-secondary"}`}
            href={reviewHref}
            aria-pressed={reviewOnly}
          >
            نیازمند بررسی ادامه یا توقف خدمات ({reviewCount.toLocaleString("fa-IR")} نفر)
          </Link>
          <a className="button button-secondary" href="/api/registrations/export">
            دریافت خروجی CSV
          </a>
        </div>
      </div>
      <small className="registration-export-note">خروجی شامل همهٔ استان‌ها و لینک خصوصی فیش است؛ بازکردن آن به ورود ادمین نیاز دارد.</small>

      <form className="registration-province-filter" method="get" action="/dashboard/admin/registrations">
        {reviewOnly && <input type="hidden" name="review" value="continuation" />}
        {reviewOnly && followup && <input type="hidden" name="followup" value={followup} />}
        <label>جست‌وجوی دانش‌آموز یا مشاور
          <input type="search" name="q" maxLength={120} defaultValue={search} placeholder="نام، شماره موبایل یا نام مشاور" />
        </label>
        <label>فیلتر استان
          <select name="province" defaultValue={province ?? ""}>
            <option value="">همهٔ استان‌ها</option>
            {provinces.map(name=><option key={name} value={name}>{name}</option>)}
          </select>
        </label>
        <button className="button secondary" type="submit">نمایش دانش‌آموزان</button>
      </form>
      {reviewOnly && followupCounts && <nav className="renewal-followup-tabs" aria-label="پیگیری تمدید">
        <Link href={hrefFor({followup: null})} aria-current={!followup ? "page" : undefined}>همه {reviewCount.toLocaleString("fa-IR")}</Link>
        {renewalFollowupFilters.map(filter => <Link key={filter} href={hrefFor({followup: filter})} aria-current={followup === filter ? "page" : undefined}>
          {renewalFollowupFilterLabels[filter]} {(followupCounts[filter] ?? 0).toLocaleString("fa-IR")}
        </Link>)}
      </nav>}
      <div className="registration-summary" aria-label="خلاصه دانش‌آموزها">
        <span>فیش‌های منتظر تأیید و بدون مشاور <strong>{waiting.toLocaleString("fa-IR")}</strong></span>
        <span>{search ? "نتایج جست‌وجو" : province ? "دانش‌آموزهای این استان" : reviewOnly ? "دانش‌آموزهای نیازمند بررسی" : "کل دانش‌آموزها"} <strong>{total.toLocaleString("fa-IR")}</strong></span>
        <span>بدون مشاور <strong>{unassigned.toLocaleString("fa-IR")}</strong></span>
        <span>دارای مشاور <strong>{assigned.toLocaleString("fa-IR")}</strong></span>
      </div>

      {!total ? (
        <p>{search ? "دانش‌آموزی با این جست‌وجو پیدا نشد." : reviewOnly ? "دانش‌آموزی اکنون نیازمند بررسی ادامه یا توقف خدمات نیست." : province ? `دانش‌آموزی برای استان ${province} پیدا نشد.` : "هنوز دانش‌آموزی در این فهرست نیست."}</p>
      ) : (
        <div className="registration-table-wrap">
          <table>
            <thead>
              <tr>
                <th>دانش‌آموز و تماس</th>
                <th>پایه و رشته</th>
                <th>محل سکونت</th>
                <th>دوره و توضیحات</th>
                <th>وضعیت و فیش</th>
                <th>مشاور و فعال‌سازی</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((row) => {
                const isActive = row.registration_status === "active";
                const isDisabled = row.registration_status === "disabled";
                const hasReceipt = Boolean(row.receipt_path);
                const canActivate = !isActive && !isDisabled && (hasReceipt
                  ? row.registration_status === "pending"
                  : Boolean(row.has_account_details));
                const canAssign = isActive && !row.counselor_id;
                const priorityReceipt = isPendingUnassignedReceipt(row);
                const reviewPlanCount = row.review_plan_count;

                return (
                  <ReviewRow key={row.student_id} review={reviewOnly} rowClassName={priorityReceipt ? "registration-priority-row" : hasReceipt ? "registration-receipt-row" : "registration-ordinary-row"} summary={<>
                    <strong>{row.full_name || "نام ثبت نشده"}</strong>
                    <small>{[row.grade ? `پایه ${row.grade.toLocaleString("fa-IR")}` : "", row.study_field ? studyFieldLabels[row.study_field] : "", `مشاور: ${row.counselor_name || counselors.find((counselor) => counselor.id === row.counselor_id)?.full_name || "—"}`].filter(Boolean).join(" · ")}</small>
                    <LastPlanDates weekStart={row.last_plan_week_start} savedAt={row.last_plan_saved_at} />
                  </>}>
                    <td data-label="دانش‌آموز و تماس"><div className="registration-cell-content">
                      <strong>{row.full_name || "نام ثبت نشده"}</strong>
                      {priorityReceipt && <small className="registration-priority-label">اولویت بررسی · فیش ارسال شده</small>}
                      <small dir="ltr">{row.phone || "شماره ثبت نشده"}</small>
                      <small dir="ltr">
                        {row.telegram_id ? `@${row.telegram_id}` : "تلگرام ثبت نشده"}
                      </small>
                      {reviewOnly && reviewPlanCount && (row.rounds_without_renewal ?? 0) >= 2 && (
                        <span className="renewal-rounds-badge">{(row.rounds_without_renewal ?? 0).toLocaleString("fa-IR")} دور بدون تمدید</span>
                      )}
                      {reviewOnly && reviewPlanCount && <div className="renewal-followup">
                        <strong>پیگیری تمدید</strong>
                        <div className="renewal-followup-options">
                          {renewalFollowupStatuses.map(status => {
                            const current = (row.followup_status ?? "not_messaged") === status;
                            return <form key={status} action={setRenewalFollowup}>
                              {directoryContext}
                              <input type="hidden" name="student_id" value={row.student_id} />
                              <input type="hidden" name="review_plan_count" value={reviewPlanCount} />
                              <input type="hidden" name="status" value={status} />
                              <button type="submit" aria-pressed={current} disabled={current}>{renewalFollowupLabels[status]}</button>
                            </form>;
                          })}
                        </div>
                        {row.followup_at && <small>ثبت شد: {formatTehranPersianDay(row.followup_at)}{row.followup_by_name ? `، ${row.followup_by_name}` : ""}</small>}
                        {row.previous_followup_status && <small>دور قبل: {renewalFollowupLabels[row.previous_followup_status]}{row.previous_followup_at ? `، ${formatTehranPersianDay(row.previous_followup_at)}` : ""}{row.previous_followup_by_name ? `، ${row.previous_followup_by_name}` : ""}</small>}
                        <small>هر دور جدید از نو شروع می‌شه.</small>
                      </div>}
                    </div></td>
                    <td data-label="پایه و رشته"><div className="registration-cell-content">
                      {row.grade ? `پایه ${row.grade.toLocaleString("fa-IR")}` : "—"}
                      <small>
                        {row.study_field
                          ? studyFieldLabels[row.study_field]
                          : row.grade === 9 ? "بدون رشته" : "رشته ثبت نشده"}
                      </small>
                    </div></td>
                    <td data-label="محل سکونت"><div className="registration-cell-content">
                      {row.province || "—"}
                      <small>{row.city || "—"}</small>
                    </div></td>
                    <td className="registration-course-details" data-label="دوره و توضیحات"><div className="registration-cell-content">
                      <small>درخواست دانش‌آموز (نه دورهٔ فعال)</small>
                      <strong>{courseTypeLabel(row.course_type) || "دوره انتخاب نشده"}</strong>
                      {row.course_duration_months && (
                        <small>{courseDurationLabel(row.course_duration_months)}</small>
                      )}
                      <small>دورهٔ اختصاص‌یافته توسط مدیر</small>
                      <strong>{courseTypeLabel(row.service_course_type) || "بدون دورهٔ اختصاص‌یافته"}</strong>
                      {row.service_course_duration_months && <small>{courseDurationLabel(row.service_course_duration_months)}</small>}
                      {row.additional_notes && <p>{row.additional_notes}</p>}
                    </div></td>
                    <td data-label="وضعیت و فیش"><div className="registration-cell-content">
                      <strong>
                        {row.registration_status === "incomplete" && row.has_account_details
                          ? "اطلاعات کامل؛ خدمات غیرفعال"
                          : registrationLabels[row.registration_status] ??
                            row.registration_status}
                      </strong>
                      {reviewOnly ? (() => {
                        const renewal = renewals.get(row.student_id);
                        const lastPlan = <LastPlanDates weekStart={row.last_plan_week_start} savedAt={row.last_plan_saved_at} />;
                        if (renewalsFailed) return <small role="alert">فیش‌های تمدید دریافت نشد؛ صفحه را تازه کن.</small>;
                        if (!renewal) return <>
                          <small>فیش ارسال نشده</small>
                          {isActive && <RequiredFieldsForm action={uploadRenewalReceipt} className="registration-receipt-upload">
                            {directoryContext}
                            <input name="student_id" type="hidden" value={row.student_id} />
                            <label>
                              <span>بارگذاری فیش دریافت‌شده در تلگرام</span>
                              <input name="receipt" type="file" accept="image/jpeg,image/png,image/webp" required data-required-message="لطفاً فیش را انتخاب کن" aria-label={`عکس فیش ${row.full_name || "دانش‌آموز"}`} />
                            </label>
                            <small>عکس JPG، PNG یا WebP تا ۵ مگابایت.</small>
                            <button type="submit" className="button button-secondary">ثبت فیش برای این دانش‌آموز</button>
                          </RequiredFieldsForm>}
                          {lastPlan}
                        </>;
                        return <>
                          <small className="registration-priority-label">فیش ارسال شده</small>
                          <Link href={`/api/renewals/${renewal.id}/receipt`} target="_blank" rel="noopener">مشاهده فیش واریزی</Link>
                          <small>مبلغ واریز: {renewal.payable_price.toLocaleString("fa-IR")} تومان{renewal.discount_percent > 0 ? ` · تخفیف ${renewal.discount_percent.toLocaleString("fa-IR")}٪` : ""}</small>
                          {lastPlan}
                        </>;
                      })() : (
                      row.receipt_path ? (
                        <Link
                          href={`/api/registrations/${row.student_id}/receipt`}
                          target="_blank"
                          rel="noopener"
                        >
                          مشاهده فیش واریزی
                        </Link>
                      ) : (
                        <small>
                          {row.registration_status === "active"
                            ? "حساب فعلی ـ نیاز به ثبت‌نام مجدد ندارد"
                            : "فیش ارسال نشده"}
                        </small>
                      ))}
                    </div></td>
                    <td className="registration-actions-cell" data-label="مشاور و فعال‌سازی"><div className="registration-cell-content">
                      <small>
                        {row.counselor_id
                          ? `مشاور فعلی: ${row.counselor_name || counselors.find((counselor) => counselor.id === row.counselor_id)?.full_name || "تخصیص داده شده"}`
                          : "هنوز اختصاص داده نشده"}
                      </small>

                      {audience === "admin" && (canActivate || canAssign) && (
                        <RequiredFieldsForm action={canActivate ? activateStudent : assignCounselor} className="registration-student-actions">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          {canActivate && <input name="expected_receipt_path" type="hidden" value={row.receipt_path ?? ""} />}

                          {row.counselor_id ? (
                            <input name="counselor_id" type="hidden" value={row.counselor_id} />
                          ) : <label className="registration-counselor-picker">
                            <span>مشاور</span>
                            <select
                              aria-label={`انتخاب مشاور برای ${row.full_name || "دانش‌آموز"}`}
                              data-required-message="لطفاً مشاور را انتخاب کن"
                              name="counselor_id"
                              required
                              defaultValue={row.counselor_id ?? ""}
                              disabled={!counselors.length}
                            >
                              <option value="" disabled>
                                انتخاب مشاور
                              </option>
                              {counselors.map((counselor) => (
                                <option key={counselor.id} value={counselor.id}>
                                  {counselor.full_name || "مشاور نووا"}
                                </option>
                              ))}
                            </select>
                          </label>}

                          {!row.counselor_id && !counselors.length && <small role="status">مشاور تأییدشده‌ای برای تخصیص موجود نیست.</small>}

                          {canActivate && <AdminFinalCoursePicker />}

                          {canActivate && (
                            <small className="registration-activation-path" role="status">
                              {hasReceipt
                                ? "مسیر فیش: پس از بررسی فیش، تأیید آن ثبت و حساب فعال می‌شود."
                                : "مسیر بدون فیش: فعال‌سازی دستی ثبت می‌شود؛ پرداختی تأیید نمی‌شود."}
                            </small>
                          )}
                          <div className="registration-action-buttons">
                            {canActivate ? (
                              <ActivationSubmitButton hasReceipt={hasReceipt} disabled={!row.counselor_id && !counselors.length} />
                            ) : (
                              <button className="button button-secondary" type="submit" disabled={!counselors.length}>
                                اختصاص مشاور به حساب فعال
                              </button>
                            )}
                          </div>
                        </RequiredFieldsForm>
                      )}
                      {audience === "admin" && !isActive && !isDisabled && row.has_account_details && (
                        <RequiredFieldsForm action={uploadStudentReceipt} className="registration-receipt-upload">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <input name="expected_receipt_path" type="hidden" value={row.receipt_path ?? ""} />
                          <label>
                            <span>{hasReceipt ? "جایگزینی فیش دریافت‌شده در تلگرام" : "بارگذاری فیش دریافت‌شده در تلگرام"}</span>
                            <input name="receipt" type="file" accept="image/jpeg,image/png,image/webp" required data-required-message="لطفاً فیش را انتخاب کن" aria-label={`عکس فیش ${row.full_name || "دانش‌آموز"}`} />
                          </label>
                          <small>عکس JPG، PNG یا WebP تا ۵ مگابایت؛ ثبت فیش به معنی تأیید پرداخت نیست.</small>
                          <button type="submit" className="button button-secondary">ثبت فیش برای این دانش‌آموز</button>
                        </RequiredFieldsForm>
                      )}
                      {isActive && (
                        <RequiredFieldsForm action={changeStudentCourse} className="registration-admin-control registration-course-control">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <input name="expected_service_course_type" type="hidden" value={row.service_course_type ?? ""} />
                          <input name="expected_service_course_duration_months" type="hidden" value={row.service_course_duration_months ?? ""} />
                          <AdminFinalCoursePicker initialCourse={row.service_course_type} initialMonths={row.service_course_duration_months} />
                          <small>اصلاح دوره فقط برای حساب فعال است؛ مشاور، فیش و درخواست ثبت‌شدهٔ دانش‌آموز تغییر نمی‌کنند.</small>
                          <CourseChangeSubmitButton />
                        </RequiredFieldsForm>
                      )}
                      {isActive && row.counselor_id && (
                        <RequiredFieldsForm action={changeStudentCounselor} className="registration-admin-control">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <input name="expected_counselor_id" type="hidden" value={row.counselor_id} />
                          <label className="registration-counselor-picker">
                            <span>تغییر مشاور</span>
                            <select name="counselor_id" required defaultValue="" data-required-message="لطفاً مشاور را انتخاب کن"
                              aria-label={`مشاور جدید ${row.full_name || "دانش‌آموز"}`}
                              disabled={!counselors.some(c => c.id !== row.counselor_id)}>
                              <option value="" disabled>انتخاب مشاور جدید</option>
                              {counselors.filter(c => c.id !== row.counselor_id).map(c =>
                                <option key={c.id} value={c.id}>{c.full_name || "مشاور نووا"}</option>)}
                            </select>
                          </label>
                          <small>برنامه‌ها و آزمون‌های قبلی محفوظ می‌مانند و مشاور جدید سوابق را می‌بیند.</small>
                          <RegistrationManagementButton label="ثبت تغییر مشاور"
                            message="مشاور فعلی دسترسی خود را به این دانش‌آموز از دست می‌دهد و مشاور جدید سوابق را می‌بیند. تغییر انجام شود؟"
                            disabled={!counselors.some(c => c.id !== row.counselor_id)} />
                        </RequiredFieldsForm>
                      )}
                      {reviewOnly && isActive && renewals.get(row.student_id) && (
                        <RequiredFieldsForm action={approveRenewalAndContinue} className="registration-admin-control">
                          {directoryContext}
                          <input name="request_id" type="hidden" value={renewals.get(row.student_id)!.id} />
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <input name="expected_plan_count" type="hidden" value={reviewPlanCount ?? ""} />
                          <RegistrationManagementButton label="ادامهٔ خدمات تأیید شد"
                            message="فیش بررسی شد و ادامهٔ خدمات این دانش‌آموز تأیید شود؟ پیام تمدید از پنل دانش‌آموز برداشته می‌شود و دانش‌آموز به روال عادی برمی‌گردد." />
                        </RequiredFieldsForm>
                      )}
                      {reviewOnly && isActive && reviewPlanCount && !renewals.get(row.student_id) && (
                        <RequiredFieldsForm action={continueStudentPlanServiceReview} className="registration-admin-control">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <input name="expected_plan_count" type="hidden" value={reviewPlanCount} />
                          <RegistrationManagementButton label="ادامهٔ خدمات تأیید شد"
                            message="ادامهٔ خدمات این دانش‌آموز برای این مرحله تأیید شود؟ دانش‌آموز فعال می‌ماند و در مضرب چهار بعدی دوباره بررسی می‌شود." />
                        </RequiredFieldsForm>
                      )}
                      {isActive && (
                        <RequiredFieldsForm action={disableStudent} className="registration-admin-control registration-disable-control">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <input name="expected_counselor_id" type="hidden" value={row.counselor_id ?? ""} />
                          <RegistrationManagementButton label="غیرفعال‌سازی خدمات" className="button button-secondary"
                            message="خدمات این دانش‌آموز غیرفعال شود؟ مشاور برداشته می‌شود و برنامه‌ها و آزمون‌ها تا فعال‌سازی دوباره پنهان می‌مانند؛ سوابق حذف نمی‌شوند." />
                        </RequiredFieldsForm>
                      )}
                      {isDisabled && (
                        <RequiredFieldsForm action={resumeStudent} className="registration-admin-control">
                          {directoryContext}
                          <input name="student_id" type="hidden" value={row.student_id} />
                          <label className="registration-counselor-picker">
                            <span>مشاور برای فعال‌سازی دوباره</span>
                            <select name="counselor_id" required defaultValue="" data-required-message="لطفاً مشاور را انتخاب کن"
                              aria-label={`مشاور برای فعال‌سازی دوبارهٔ ${row.full_name || "دانش‌آموز"}`}
                              disabled={!counselors.length}>
                              <option value="" disabled>انتخاب مشاور</option>
                              {counselors.map(c => <option key={c.id} value={c.id}>{c.full_name || "مشاور نووا"}</option>)}
                            </select>
                          </label>
                          <AdminFinalCoursePicker initialCourse={row.service_course_type} initialMonths={row.service_course_duration_months} />
                          <small>سوابق قبلی بدون تغییر، دوباره قابل مشاهده می‌شوند. دورهٔ قبلی در فرم انتخاب شده و می‌توانی آن را تغییر دهی یا حذف کنی.</small>
                          <RegistrationManagementButton label="فعال‌سازی دوباره و اختصاص مشاور"
                            message="خدمات دانش‌آموز دوباره فعال شود و سوابق برنامه‌ها و آزمون‌ها نمایش داده شوند؟"
                            disabled={!counselors.length} />
                        </RequiredFieldsForm>
                      )}
                      {audience === "admin" && !isActive && !isDisabled && !canActivate && (
                        <small className="registration-assignment-note" role="status">
                          {hasReceipt
                            ? "فیش ثبت شده اما وضعیت ثبت‌نام نیاز به بررسی دارد؛ حساب از مسیر بدون فیش فعال نمی‌شود."
                            : "برای فعال‌سازی بدون فیش، ابتدا اطلاعات حساب دانش‌آموز باید تکمیل شود."}
                        </small>
                      )}
                    </div></td>
                  </ReviewRow>
                );
              })}
            </tbody>
          </table>
        </div>
      )}
      {total > 0 && <nav className="registration-pagination" aria-label="صفحه‌های دانش‌آموزان">
        <span>صفحهٔ {page.toLocaleString("fa-IR")} از {pages.toLocaleString("fa-IR")}</span>
        <div>
          {registrationPageNumbers(page, pages).map((number, index) => number === "ellipsis"
            ? <span key={`gap-${index}`} aria-hidden="true">…</span>
            : <Link key={number} href={hrefFor({page:number})} aria-label={`صفحهٔ ${number.toLocaleString("fa-IR")}`} aria-current={number === page ? "page" : undefined}>{number.toLocaleString("fa-IR")}</Link>)}
        </div>
      </nav>}
    </section>
  );
}

/** Renewal review (migration 280): the latest published plan, so admins can tell the student its dates. */
function LastPlanDates({ weekStart, savedAt }: { weekStart?: string | null; savedAt?: string | null }) {
  if (!weekStart) return null;
  return <>
    <small className="registration-last-plan">آخرین برنامه: {formatPersianWeekRange(weekStart)}</small>
    {savedAt && <small className="registration-last-plan">ثبت برنامه: {formatTehranPersianDay(savedAt)}</small>}
  </>;
}
