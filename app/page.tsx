import Link from "next/link";
import Image from "next/image";
import { LandingHeader } from "@/components/landing-header";
import { LandingHero } from "@/components/landing-hero";
import { BiologyNotesSection } from "@/components/biology-notes-section";
import { parseBiologyCatalog } from "@/lib/biology-notes";
import "./biology-notes.css";
import { LandingMotion } from "@/components/landing-motion";
import { WhyNova } from "@/components/why-nova";
import { PathFinder, type PathFinderDesign } from "@/components/path-finder";
import { MagazineLatest, type MagazineDesign, type LatestResource } from "@/components/magazine-latest";
import { getRequestUser } from "@/lib/supabase/request-auth";
import { getHeaderAccount } from "@/lib/auth";
import { signOut } from "@/app/dashboard/actions";
import { createClient } from "@/lib/supabase/server";
import "./landing-v2d.css";
import "./landing-approved.css";
import "./why-nova.css";
import "./path-finder.css";
import "./courses.css";
import "./magazine-latest.css";
import "./konkur-news.css";
import { KonkurNewsLatest } from "@/components/konkur-news-latest";
import { PodcastsLatest } from "@/components/podcasts-latest";
import { getPublishedPodcasts } from "@/lib/podcasts";
import "./podcasts/podcasts.css";
import "./editorial-light-themes.css";
import "./social-light-preview.css";
import "./landing-white-sections.css";
import "./landing-mobile.css";
import "./landing-hero-refresh.css";
import "./landing-motion.css";
import { getPublishedNews } from "@/lib/news";
import { loadClosedCourseFields, loadCourseOffers } from "@/lib/load-course-offers";
import { parseCourseContext } from "@/lib/courses";

export default async function Home({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const params = await searchParams;
  const initialCourseContext = parseCourseContext(params);
  const pathDesign: PathFinderDesign = params.path === "peach" || params.path === "horizon" ? params.path : "sky";
  const editorialTheme = ["ice", "paper", "peach"].includes(String(params.editorial)) ? String(params.editorial) : "ice";
  const socialTheme = ["cards", "rows", "split"].includes(String(params.social)) ? String(params.social) : "rows";
  const magDesign: MagazineDesign = "warm";
  const supabase = await createClient();
  // Independent reads must not pay four cross-region round trips in series.
  const [{data}, {news,error:newsUnavailable}, {podcasts,error:podcastsUnavailable}, {user}, offers, notesResult, closedFields, account] = await Promise.all([
    supabase.from("resources")
      .select("id,title,summary,body,resource_type,subject,published_at")
      .eq("status", "published")
      .order("published_at", { ascending: false }).limit(3),
    getPublishedNews(3),
    getPublishedPodcasts(3),
    getRequestUser(),
    loadCourseOffers(),
    supabase.rpc("biology_public_catalog"),
    loadClosedCourseFields(),
    getHeaderAccount(),
  ]);
  const latestResources = (data ?? []) as LatestResource[];

  return (
    <main className={`landing-v2d${editorialTheme ? ` editorial-theme--${editorialTheme}` : ""}`}>
      <LandingMotion />
      <LandingHeader isAuthenticated={Boolean(user)} account={account} signOutAction={signOut} />
      <LandingHero />

      <section className="proof" aria-label="مسیر تحصیلی">
        <div className="container proof-grid">
          <div className="proof-item" data-landing-motion="initial">
            <span className="step-label">دهم</span>
            <h4>ساخت پایه قوی</h4>
            <p>شروع درست با منابع پایه</p>
          </div>
          <div className="proof-item" data-landing-motion="initial">
            <span className="step-label">یازدهم</span>
            <h4>پیشروی هدفمند</h4>
            <p>تمرکز بر نقاط قوت</p>
          </div>
          <div className="proof-item" data-landing-motion="initial">
            <span className="step-label">دوازدهم</span>
            <h4>جمع‌بندی مطمئن</h4>
            <p>آزمون‌های آزمایشی</p>
          </div>
          <div className="proof-item" data-landing-motion="initial">
            <span className="step-label">نتیجه</span>
            <h4>تا روز نتیجه</h4>
            <p>همراهی کامل</p>
          </div>
        </div>
      </section>

      <WhyNova />

      <PathFinder design={pathDesign} initialContext={initialCourseContext} offers={offers} closedFields={closedFields} />

      <BiologyNotesSection catalog={notesResult.error ? null : parseBiologyCatalog(notesResult.data, process.env.NEXT_PUBLIC_SUPABASE_URL ?? "")} />

      <MagazineLatest resources={latestResources} design={magDesign} />

      <PodcastsLatest podcasts={podcasts} unavailable={podcastsUnavailable} />

      <KonkurNewsLatest news={news} unavailable={newsUnavailable} />

      <section id="social" className={`social-section${socialTheme ? ` social-preview social-preview--${socialTheme}` : ""}`} aria-labelledby="social-title">
        <div className="container">
          <div className="social-head">
            <span className="eyebrow">نووا در کنار تو</span>
            <h2 id="social-title">
              در شبکه‌های اجتماعی ما را{" "}
              <span className="accent">دنبال کنید</span>
            </h2>
            <p>
              ویدئوهای آموزشی، نکته‌های برنامه‌ریزی و خبرهای تازه نووا را از
              کانال‌های رسمی دنبال کن.
            </p>
          </div>
          <div className="social-grid">
            <a
              className="social-card yt"
              href="https://www.youtube.com/@novayas"
              target="_blank"
              rel="noreferrer"
            >
              <span className="icon-box">
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="M21.6 7.2a2.8 2.8 0 0 0-2-2C17.9 4.7 12 4.7 12 4.7s-5.9 0-7.6.5a2.8 2.8 0 0 0-2 2A29 29 0 0 0 2 12a29 29 0 0 0 .4 4.8 2.8 2.8 0 0 0 2 2c1.7.5 7.6.5 7.6.5s5.9 0 7.6-.5a2.8 2.8 0 0 0 2-2A29 29 0 0 0 22 12a29 29 0 0 0-.4-4.8ZM10 15.4V8.6l5.8 3.4-5.8 3.4Z" />
                </svg>
              </span>
              <span className="text">
                <strong>یوتیوب نووا</strong>
                <small>
                  ویدئوهای آموزشی و مسیر مطالعه — هر هفته محتوای تازه برای
                  یادگیری بهتر.
                </small>
              </span>
              <span className="follow-cta">{socialTheme ? "رفتن به کانال ←" : "دنبال کردن ←"}</span>
            </a>
            <a
              className="social-card tg"
              href="https://t.me/novayasyoutube"
              target="_blank"
              rel="noreferrer"
            >
              <span className="icon-box">
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="m20.7 4.2-3 15c-.2 1.1-.9 1.4-1.8.9l-4.6-3.4-2.2 2.1c-.2.2-.5.5-1 .5l.3-4.7 8.6-7.8c.4-.3-.1-.5-.6-.2L5.8 13.3l-4.6-1.4c-1-.3-1-1 .2-1.5l17.9-6.9c.8-.3 1.6.2 1.4.7Z" />
                </svg>
              </span>
              <span className="text">
                <strong>تلگرام نووا</strong>
                <small>
                  اعلان‌ها، فایل‌ها و تازه‌ترین محتوا — اولین نفری باش که از
                  خبرهای نووا مطلع می‌شوی.
                </small>
              </span>
              <span className="follow-cta">{socialTheme ? "رفتن به کانال ←" : "دنبال کردن ←"}</span>
            </a>
            <a
              className="social-card tg tg-academy"
              href="https://t.me/academykonkorNOVA"
              target="_blank"
              rel="noreferrer"
            >
              <span className="icon-box">
                <svg viewBox="0 0 24 24" aria-hidden="true">
                  <path d="m20.7 4.2-3 15c-.2 1.1-.9 1.4-1.8.9l-4.6-3.4-2.2 2.1c-.2.2-.5.5-1 .5l.3-4.7 8.6-7.8c.4-.3-.1-.5-.6-.2L5.8 13.3l-4.6-1.4c-1-.3-1-1 .2-1.5l17.9-6.9c.8-.3 1.6.2 1.4.7Z" />
                </svg>
              </span>
              <span className="text">
                <strong>کانال آکادمی نووا</strong>
                <small>
                  مرجع آموزش و مهارت‌آموزی کنکور — آموزش اصولی و هدفمند،
                  استراتژی مطالعه و مهارت‌های سبک زندگی.
                </small>
              </span>
              <span className="follow-cta">{socialTheme ? "رفتن به کانال ←" : "دنبال کردن ←"}</span>
            </a>
          </div>
        </div>
      </section>

      <footer className="site-footer" id="about">
        <div className="container">
          <div className="footer-grid footer-grid--desktop">
            <div className="footer-about">
              <Link className="nova-footer-brand" href="/" aria-label="صفحه اصلی نووا">
                <Image src="/nova/mark.svg" width={84} height={84} alt="لوگوی N نووا" unoptimized />
              </Link>
              <p>
                آینده بهتر از امروز شروع می‌شود.
              </p>
            </div>
            <nav className="footer-col" aria-label="خدمات آموزشی">
              <h5>خدمات آموزشی</h5>
              <Link href="#find-path">دوره‌ها</Link>
              <Link href="#find-path">برنامه‌ریزی تحصیلی</Link>
              <Link href="#services">مشاوره تحصیلی</Link>
            </nav>
            <nav className="footer-col" aria-label="مطالب و مقالات">
              <h5>مطالب و مقالات</h5>
              <Link href="/mag">مجله نووا</Link>
              <Link href="/podcasts">پادکست‌ها</Link>
              <Link href="/news">اخبار کنکور</Link>
            </nav>
            <nav className="footer-col" aria-label="ارتباط با ما">
              <h5>ارتباط با ما</h5>
              <Link href="/about">درباره ما</Link>
              <Link href="/contact">تماس با ما</Link>
              <Link href="/faq">سؤالات متداول</Link>
            </nav>
          </div>

          <div className="footer-grid footer-grid--mobile">
            <div className="footer-about">
              <Link className="nova-footer-brand" href="/" aria-label="صفحه اصلی نووا"><Image src="/nova/mark.svg" width={84} height={84} alt="لوگوی N نووا" unoptimized /></Link>
              <p>
                آینده بهتر از امروز شروع می‌شود.
              </p>
            </div>
            <div className="footer-col">
              <h5>نووا</h5>
              <Link href="/about">درباره ما</Link>
              <a href="#services">خدمات</a>
              <Link href="/mag">مجله</Link>
              <Link href="/podcasts">پادکست‌ها</Link>
              <Link href="/auth">ورود</Link>
              <Link className="footer-mobile-link" href="/contact">تماس با ما</Link>
              <Link className="footer-mobile-link" href="/privacy">حریم خصوصی</Link>
            </div>
            <div className="footer-col">
              <h5>خدمات</h5>
              <a href="#services">مشاوره تحصیلی</a>
              <a href="#find-path">برنامه‌ریزی</a>
              <Link href="/mag">منابع</Link>
              <Link href="/auth?mode=signup">شروع مسیر</Link>
              <Link className="footer-mobile-link" href="/terms">شرایط استفاده</Link>
              <Link className="footer-mobile-link" href="/refund">بازگشت وجه</Link>
            </div>
            <div className="footer-col">
              <h5>قوانین و ارتباط</h5>
              <Link href="/contact">تماس با ما</Link>
              <Link href="/terms">شرایط استفاده</Link>
              <Link href="/privacy">حریم خصوصی</Link>
              <Link href="/refund">بازگشت وجه</Link>
            </div>
          </div>
          <div className="footer-bottom">© ۱۴۰۵ نووا. تمام حقوق محفوظ است.</div>
        </div>
      </footer>
    </main>
  );
}
