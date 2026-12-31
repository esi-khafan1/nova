import Link from "next/link";
import { Logo } from "@/components/logo";
import { LandingHeader } from "@/components/landing-header";
import "@/app/landing-approved.css";
import "@/app/student-panel.css";
import "@/app/courses.css";
import "@/app/counselor-panel.css";
import "@/app/exam-panel-refresh.css";
import { signOut } from "@/app/dashboard/actions";
import type { AppRole } from "@/lib/auth";
import { StudentRenewalBanner } from "@/components/dashboard/student-renewal-banner";

const labels: Record<AppRole, string> = {
  student: "دانش‌آموز",
  counselor: "مشاور",
  admin: "مدیر",
  exam_designer: "طراح آزمون",
  content_manager: "مدیر محتوا",
  support_agent: "پشتیبان سایت",
};

function NavIcon({
  type,
}: {
  type: "home" | "exam" | "site" | "admin" | "plan" | "content" | "account";
}) {
  const paths = {
    home: (
      <>
        <path d="M3 11.5 12 4l9 7.5" />
        <path d="M5.5 10v9.5h13V10" />
      </>
    ),
    exam: (
      <>
        <path d="M4 5h16v4H4zM4 13h16v6H4z" />
        <path d="M8 9v4m4-4v4m4-4v4" />
      </>
    ),
    site: (
      <>
        <circle cx="12" cy="12" r="9" />
        <path d="M3 12h18M12 3c2.5 2.5 3.8 5.5 3.8 9S14.5 18.5 12 21M12 3C9.5 5.5 8.2 8.5 8.2 12S9.5 18.5 12 21" />
      </>
    ),
    admin: (
      <>
        <path d="M4 19v-7m6 7V5m6 14v-4m4 4H2" />
      </>
    ),
    plan: (
      <>
        <rect x="4" y="5" width="16" height="15" rx="2" />
        <path d="M8 3v4m8-4v4M4 10h16" />
      </>
    ),
    content: (
      <>
        <path d="M4 4h16v16H4z" />
        <path d="M8 8h8M8 12h8M8 16h5" />
      </>
    ),
    account: (
      <>
        <circle cx="12" cy="8" r="4" />
        <path d="M4.5 21a7.5 7.5 0 0 1 15 0" />
      </>
    ),
  };
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.8"
      aria-hidden="true"
    >
      {paths[type]}
    </svg>
  );
}

export function DashboardShell({
  role,
  name,
  children,
  variant = "default",
  isSuperAdmin = false,
  hideRenewal = false,
}: {
  role: AppRole;
  name: string;
  children: React.ReactNode;
  variant?: "default" | "student-focus" | "counselor-planner";
  isSuperAdmin?: boolean;
  hideRenewal?: boolean;
}) {
  const links: {
    href: string;
    label: string;
    icon: "home" | "exam" | "site" | "admin" | "plan" | "content" | "account";
  }[] = [
    { href: `/dashboard/${role}`, label: "نمای کلی", icon: "home" },
    ...(role === "counselor"
      ? [
          {
            href: "/dashboard/counselor/budget",
            label: "بودجه‌بندی سالانه",
            icon: "plan" as const,
          },
          {
            href: "/dashboard/counselor/exams",
            label: "کارنامه‌های آزمون",
            icon: "exam" as const,
          },
          {
            href: "/dashboard/counselor/exam-pdfs",
            label: "PDF آزمون‌ها",
            icon: "exam" as const,
          },
          {
            href: "/dashboard/counselor/content",
            label: "استودیوی محتوا",
            icon: "content" as const,
          },
          {
            href: "/dashboard/counselor/news",
            label: "اخبار کنکور",
            icon: "content" as const,
          },
          {href: "/dashboard/counselor/podcasts", label: "پادکست‌ها", icon: "content" as const},
        ]
      : []),
    ...(role === "student"
      ? [
          {
            href: "/dashboard/student/exams",
            label: "کارنامه‌های آزمون",
            icon: "exam" as const,
          },
          {
            href: "/dashboard/student/account",
            label: "حساب کاربری",
            icon: "account" as const,
          },
        ]
      : []),
    ...(role === "admin"
      ? [
          {href:"/dashboard/admin/registrations",label:"خدمات دانش‌آموزان",icon:"admin" as const},
          {href:"/dashboard/admin/trial-plans",label:"برنامهٔ مشاورهای تازه",icon:"admin" as const},
          ...(isSuperAdmin ? [
            {href:"/dashboard/admin/courses",label:"دوره‌ها",icon:"admin" as const},
            {href:"/dashboard/admin/biology-notes",label:"قیمت جزوه‌ها",icon:"admin" as const},
            {href:"/dashboard/admin/student-login",label:"مدیریت ورود دانش‌آموزان",icon:"admin" as const},
          ] : []),
          {
            href: "/dashboard/admin/password-recovery",
            label: "بازیابی رمز عبور",
            icon: "admin" as const,
          },
          {
            href: "/dashboard/admin/users",
            label: "نقش‌ها و پنل‌ها",
            icon: "admin" as const,
          },
        ]
      : []),
    ...(role!=="student" ? [{href:"/dashboard/account",label:"حساب کاربری",icon:"account" as const}] : []),
    { href: "/", label: "مشاهده سایت", icon: "site" },
  ];
  if(role === "support_agent") return <div className="student-portal"><LandingHeader isAuthenticated supportAgentPanel account={{ name, role }} signOutAction={signOut} /><main className="student-portal-main">{children}</main><footer className="student-portal-footer"><Link href="/dashboard/support_agent">پنل پشتیبان سایت</Link><Link href="/">مشاهده سایت</Link><Link href="/dashboard/account">اتصال شماره</Link><form action={signOut}><button>خروج از حساب</button></form></footer></div>;
  if (role === "content_manager") return <div className="student-portal"><LandingHeader isAuthenticated contentManagerPanel account={{ name, role }} signOutAction={signOut} /><main className="student-portal-main"><section className="portal-heading"><div><span>پنل مدیر محتوا</span><h1>{name || "مدیر محتوا"}</h1></div><div style={{display:"flex",gap:10,flexWrap:"wrap"}}><Link className="button button-secondary" href="/dashboard/content_manager">میز بررسی محتوا</Link><Link className="button" href="/dashboard/content_manager/biology-notes">مدیریت جزوه‌ها</Link><Link className="button button-secondary" href="/dashboard/content_manager/exam-pdfs">PDF آزمون‌ها</Link></div></section>{children}</main><footer className="student-portal-footer"><Link href="/dashboard/content_manager">پنل مدیر محتوا</Link><Link href="/">مشاهده سایت</Link><Link href="/dashboard/account">اتصال شماره</Link><form action={signOut}><button>خروج از حساب</button></form></footer></div>;
  if (role === "student") return <div className="student-portal"><LandingHeader isAuthenticated studentPanel account={{ name, role }} signOutAction={signOut} /><main className="student-portal-main">{!hideRenewal && <StudentRenewalBanner/>}{children}</main><footer className="student-portal-footer"><Link href="/dashboard/student">پنل من</Link><Link href="/dashboard/student/account">حساب کاربری</Link><form action={signOut}><button>خروج از حساب</button></form></footer></div>;
  if(role === "counselor") {
    const counselorTools = <nav className="cp-tools" aria-label="ابزارهای مشاور"><Link href="/dashboard/counselor">نمای کلی</Link><Link href="/dashboard/counselor/students">دانش‌آموزان</Link>{links.filter(l=>l.href!=="/dashboard/counselor"&&l.href!=="/").map(l=><Link href={l.href} key={l.href}>{l.label}</Link>)}</nav>;
    return <div className={`student-portal counselor-portal${variant === "counselor-planner" ? " counselor-planner-portal" : ""}`}><LandingHeader isAuthenticated counselorPanel account={{ name, role }} signOutAction={signOut} /><main className="student-portal-main"><div className="cp-identity"><span>{name || "مشاور نووا"}</span><span>پنل مشاور</span></div>{variant === "counselor-planner" ? <details className="planner-navigation"><summary>ابزارهای مشاور</summary>{counselorTools}</details> : counselorTools}{children}</main><footer className="student-portal-footer"><Link href="/dashboard/counselor">پنل مشاور</Link><Link href="/">مشاهده سایت</Link><Link href="/dashboard/account">اتصال شماره</Link><form action={signOut}><button>خروج از حساب</button></form></footer></div>;
  }
  if (role === "exam_designer") return (
    <div className="student-portal exam-designer-portal">
      <LandingHeader isAuthenticated examDesignerPanel account={{ name, role }} signOutAction={signOut} />
      <main className="student-portal-main">
        <div className="ed-workspace-bar">
          <div className="ed-workspace-identity"><span className="ed-avatar" aria-hidden="true">{(name || "ن").slice(0, 1)}</span><div><strong>{name || "کاربر نووا"}</strong><span>{labels[role]}</span></div></div>
        </div>
        {children}
      </main>
      <footer className="student-portal-footer"><Link href="/dashboard/exam_designer">پنل طراح آزمون</Link><Link href="/">مشاهده سایت</Link><Link href="/dashboard/account">اتصال شماره</Link><form action={signOut}><button type="submit">خروج از حساب</button></form></footer>
    </div>
  );
  const isStudentFocus = variant === "student-focus";

  return (
    <div
      className={`portal-shell${isStudentFocus ? " student-focus-shell" : ""}`}
    >
      <aside className="portal-sidebar">
        <Logo />
        <div className="portal-user">
          <div className="portal-avatar">{(name || "ن").slice(0, 1)}</div>
          <div>
            <strong>{name || "کاربر نووا"}</strong>
            <span>{labels[role]}</span>
          </div>
        </div>
        <nav className="portal-nav" aria-label="ناوبری پنل">
          {isStudentFocus && <span className="portal-nav-label">پنل</span>}
          {links.map((link, index) => (
            <Link
              className={isStudentFocus && index === 0 ? "active" : undefined}
              key={link.href}
              href={link.href}
            >
              {isStudentFocus && <NavIcon type={link.icon} />}
              {link.label}
            </Link>
          ))}
        </nav>
        <form action={signOut}>
          <button className="portal-signout">
            {isStudentFocus && (
              <svg
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="1.8"
                aria-hidden="true"
              >
                <path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9" />
              </svg>
            )}
            خروج از حساب
          </button>
        </form>
      </aside>
      <main className="portal-main">
        <header className="portal-mobile-header">
          <Logo />
          <span>{labels[role]}</span>
        </header>
        <nav className="portal-mobile-nav" aria-label="ناوبری پنل">
          {links.map((link) => (
            <Link key={link.href} href={link.href}>
              {link.label}
            </Link>
          ))}
          <form action={signOut}>
            <button>خروج</button>
          </form>
        </nav>
        {children}
      </main>
    </div>
  );
}
