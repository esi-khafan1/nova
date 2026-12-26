import { requireProfile } from "@/lib/auth";
import { hasSuperAdminAccess } from "@/lib/super-admin";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { RegistrationDirectory } from "@/components/dashboard/registration-directory";
import { provinces } from "@/lib/registration";
import { parseRenewalFollowupFilter } from "@/lib/renewal-followup";

export default async function Registrations({
  searchParams,
}: {
  searchParams: Promise<Record<string, string | undefined>>;
}) {
  const context = await requireProfile(["admin"]);
  const { profile } = context;
  const [params, isSuperAdmin] = await Promise.all([searchParams, hasSuperAdminAccess(context)]);

  return (
    <DashboardShell role="admin" name={profile.full_name} isSuperAdmin={isSuperAdmin}>
      <section className="portal-heading">
        <div>
          <span>مدیریت نووا</span>
          <h1>خدمات دانش‌آموزان</h1>
        </div>
      </section>

      {params.error === "plan-review" && (
        <p className="portal-alert error" role="alert">ثبت ادامهٔ خدمات انجام نشد؛ ممکن است برنامهٔ تازه‌ای منتشر شده یا این بررسی قبلاً ثبت شده باشد. صفحه را تازه کن و دوباره بررسی کن.</p>
      )}
      {["disable", "resume", "reassign"].includes(params.error ?? "") && (
        <p className="portal-alert error" role="alert">عملیات انجام نشد؛ ممکن است وضعیت دانش‌آموز یا مشاور از زمان بازشدن صفحه تغییر کرده باشد. صفحه را تازه کن و فقط مشاور تأییدشده انتخاب کن.</p>
      )}
      {params.error === "course-change" && <p className="portal-alert error" role="alert">دوره تغییر نکرد؛ اگر وضعیت یا دورهٔ فعلی دانش‌آموز تغییر کرده، صفحه را تازه کن. برای اصلاح، دوره یا مدت متفاوتی انتخاب کن.</p>}
      {params.error === "course" && <p className="portal-alert error" role="alert">دوره و مدت را با هم انتخاب کن یا هر دو را خالی بگذار.</p>}
      {params.error === "upload" ? (
        <p className="portal-alert error" role="alert">
          ثبت فیش انجام نشد. عکس باید JPG، PNG یا WebP و حداکثر ۵ مگابایت باشد؛ حساب دانش‌آموز باید اطلاعات کامل و راه تماس تأییدشده داشته باشد. اگر فیش تغییر کرده، صفحه را تازه کن.
        </p>
      ) : params.error === "assignment" ? (
        <p className="portal-alert error" role="alert">
          تخصیص انجام نشد؛ این دکمه فقط برای دانش‌آموزی است که از قبل فعال و بدون مشاور باشد. مشاور انتخابی هم باید تأییدشده باشد.
        </p>
      ) : params.error && !["disable", "resume", "reassign", "course", "course-change", "plan-review", "renewal-upload"].includes(params.error) ? (
        <p className="portal-alert error" role="alert">
          فعال‌سازی انجام نشد؛ اگر فیشی ارسال شده، باید همان فیش را بررسی کنی و وضعیت ثبت‌نام آمادهٔ تأیید باشد. بدون فیش، اطلاعات حساب و راه تماس تأییدشده لازم است. صفحه را تازه کن و دوباره بررسی کن.
        </p>
      ) : null}

      {params.plan_review_continued && (
        <p className="portal-alert success" role="status">
          ادامهٔ خدمات دانش‌آموز برای این مرحله تأیید شد؛ در مضرب چهار بعدی دوباره در صف بررسی قرار می‌گیرد.
        </p>
      )}
      {params.assigned && (
        <p className="portal-alert success" role="status">
          مشاور به حسابِ از قبل فعال اختصاص داده شد.
        </p>
      )}
      {params.uploaded && (
        <p className="portal-alert success" role="status">
          فیش در پروندهٔ دانش‌آموز ثبت شد؛ برای فعال‌سازی، فیش را بررسی کن و مشاور تأییدشده را انتخاب کن.
        </p>
      )}
      {params.disabled && <p className="portal-alert success" role="status">خدمات دانش‌آموز غیرفعال شد؛ مشاور برداشته شد و سوابق محفوظ ماندند.</p>}
      {params.resumed && <p className="portal-alert success" role="status">خدمات دوباره فعال و مشاور تأییدشده اختصاص یافت؛ سوابق قبلی قابل مشاهده‌اند.</p>}
      {params.course_changed && <p className="portal-alert success" role="status">دورهٔ نهایی دانش‌آموز اصلاح و در سابقهٔ مدیریتی ثبت شد؛ وضعیت خدمات و مشاور تغییر نکردند.</p>}
      {params.reassigned && <p className="portal-alert success" role="status">مشاور تغییر کرد؛ مشاور قبلی دیگر به سوابق دانش‌آموز دسترسی ندارد.</p>}
      {params.saved && (
        <p className="portal-alert success" role="status">
          حساب از مسیر مناسبِ وضعیت فیش فعال شد، مشاور اختصاص یافت و انتخاب نهایی دوره ثبت شد.
        </p>
      )}

      {params.renewal_error && <p className="portal-alert error" role="alert">ثبت بررسی تمدید انجام نشد؛ صفحه را تازه کن.</p>}
      {params.renewal_reviewed && <p className="portal-alert success" role="status">فیش تمدید تأیید شد؛ پیام تمدید از پنل دانش‌آموز برداشته شد و شمارش برنامه‌ها از نو شروع می‌شود.</p>}
      {params.renewal_uploaded && <p className="portal-alert success" role="status">فیش ثبت شد؛ بعد از بررسی، «ادامهٔ خدمات تأیید شد» را بزن.</p>}
      {params.error === "renewal-upload" && <p className="portal-alert error" role="alert">ثبت فیش انجام نشد؛ دانش‌آموز باید فعال باشد، دوره‌اش مشخص باشد و فیش دیگری در انتظار نداشته باشد.</p>}
      <RegistrationDirectory audience="admin" province={provinces.includes(params.province??"") ? params.province : undefined} reviewOnly={params.review === "continuation"} search={(params.q ?? "").trim().slice(0, 120)} pageParam={params.page} followup={parseRenewalFollowupFilter(params.followup)} />
    </DashboardShell>
  );
}
