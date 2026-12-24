import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { formatExamSchedule } from "@/lib/exams";
import { registrationPageNumbers } from "@/lib/registration-pagination";
import { BookletRow } from "./booklet-row";
import "./exam-pdfs.css";

// Content manager only (Sahar, 2026-12-24; migration 280): question PDF, explanation PDF and
// answer key of every published booklet exam, for content work. Never shown to counselors or students.
type Booklet = {
  id: string; title: string; question_count: number; start_question_number: number | null;
  pdf_url: string | null; explanation_pdf_url: string | null; key_answers: Record<string, number> | null;
};
type Exam = { id: string; title: string; starts_at: string | null; booklets: Booklet[] };
type Result = { total: number; pages: number; page: number; exams: Exam[] };

function keyRows(booklet: Booklet) {
  const start = booklet.start_question_number ?? 1;
  const count = Math.max(0, Math.min(1000, booklet.question_count ?? 0));
  return Array.from({ length: count }, (_, index) => {
    const question = start + index;
    return { question, answer: booklet.key_answers?.[String(question)] ?? null };
  });
}

export default async function ContentManagerExamPdfsPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const { supabase, profile } = await requireProfile(["content_manager"]);
  const params = await searchParams;
  const search = (params.q ?? "").slice(0, 100);
  const requested = /^[1-9]\d{0,5}$/.test(params.page ?? "") ? Number(params.page) : 1;
  const { data, error } = await supabase.rpc("content_manager_exam_pdfs", { search_query: search, requested_page: requested });
  if (error || !data) throw new Error("Exam PDFs unavailable");
  const { exams, page, pages, total } = data as Result;
  const now = Date.now();
  const hrefFor = (target: number) => `/dashboard/content_manager/exam-pdfs?${new URLSearchParams({ ...(search ? { q: search } : {}), page: String(target) })}`;

  return <DashboardShell role="content_manager" name={profile.full_name}>
    <section className="portal-heading"><div><span>آرشیو آزمون‌ها</span><h1>PDF سؤال و پاسخ آزمون‌ها</h1><p>دفترچهٔ سؤال، پاسخ تشریحی و کلید همهٔ آزمون‌های منتشرشده.</p></div></section>
    <section className="portal-card cm-exam-search">
      <form method="get" action="/dashboard/content_manager/exam-pdfs">
        <label>جست‌وجوی آزمون<input name="q" defaultValue={search} placeholder="نام آزمون" maxLength={100} /></label>
        <button type="submit" className="button button-secondary">جست‌وجو</button>
      </form>
    </section>
    {!exams.length ? <section className="portal-card"><p className="portal-empty">{search ? "آزمونی با این نام پیدا نشد." : "هنوز آزمون منتشرشده‌ای نیست."}</p></section>
      : <div className="cm-exam-pdfs">
        {exams.map(exam => <article key={exam.id} className="portal-card cm-exam-pdf-card">
          <header>
            <div><h2>{exam.title}</h2>{exam.starts_at && <p>تاریخ: {formatExamSchedule(exam.starts_at)}</p>}</div>
            {exam.starts_at && <span className="cm-exam-pdf-when">{Date.parse(exam.starts_at) > now ? "پیش‌رو" : "برگزار شده"}</span>}
          </header>
          <ul>
            {exam.booklets.map(booklet => <li key={booklet.id}>
              <BookletRow title={booklet.title} questionCount={booklet.question_count} pdfUrl={booklet.pdf_url} explanationUrl={booklet.explanation_pdf_url}
                keyCells={booklet.key_answers && Object.keys(booklet.key_answers).length ? keyRows(booklet) : []} />
            </li>)}
          </ul>
        </article>)}
      </div>}
    {total > 0 && pages > 1 && <nav className="cm-exam-pagination" aria-label="صفحه‌های آزمون‌ها">
      <span>صفحهٔ {page.toLocaleString("fa-IR")} از {pages.toLocaleString("fa-IR")}</span>
      <div>{registrationPageNumbers(page, pages).map((number, index) => number === "ellipsis"
        ? <span key={`gap-${index}`} aria-hidden="true">…</span>
        : <Link key={number} href={hrefFor(number)} aria-current={number === page ? "page" : undefined}>{number.toLocaleString("fa-IR")}</Link>)}</div>
    </nav>}
  </DashboardShell>;
}
