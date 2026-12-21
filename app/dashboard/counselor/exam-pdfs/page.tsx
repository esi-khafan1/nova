import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { formatExamSchedule } from "@/lib/exams";
import { toPersianDigits } from "@/lib/persian-date";

type Student = { student_id: string; full_name: string; is_selected: boolean };
import { daysUntilLabel, groupExamPdfs, type ExamPdfRow as Row } from "@/lib/exam-pdfs";

export default async function CounselorExamPdfsPage({
  searchParams,
}: {
  searchParams: Promise<Record<string, string | undefined>>;
}) {
  const { supabase, profile } = await requireProfile(["counselor"]);
  const params = await searchParams;
  const { data: directoryData, error: directoryError } = await supabase.rpc("counselor_student_directory");
  if (directoryError) throw new Error("Student directory unavailable");
  const students = ((directoryData ?? []) as Student[]).filter(student => student.is_selected);
  const student = students.find(row => row.student_id === params.student) ?? students[0];
  const { data, error } = student
    ? await supabase.rpc("counselor_student_exam_pdfs", { target_student_id: student.student_id })
    : { data: [], error: null };
  if (error) throw new Error("Exam PDFs unavailable");
  const exams = groupExamPdfs((data ?? []) as Row[]);

  return <DashboardShell role="counselor" name={profile.full_name}>
    <section className="portal-heading"><div><span>آزمون‌های پیش‌رو</span><h1>PDF آزمون‌های دانش‌آموز</h1><p>دفترچه‌های آزمون‌های ۷ روز آینده را بگیر و برای دانش‌آموز بفرست.</p></div></section>
    <section className="portal-card exam-list-section">
      <form className="counselor-exam-student-picker" method="get" action="/dashboard/counselor/exam-pdfs">
        <label>PDF کدام دانش‌آموز؟
          <select name="student" defaultValue={student?.student_id ?? ""} disabled={!student}>
            {students.map(row => <option key={row.student_id} value={row.student_id}>{row.full_name || "دانش‌آموز نووا"}</option>)}
          </select>
        </label>
        <button type="submit" className="button secondary" disabled={!student}>نمایش</button>
      </form>
    </section>
    {!student ? <section className="portal-card"><p className="portal-empty">هنوز دانش‌آموزی تحت مشاورهٔ شما نیست.</p></section>
      : !exams.length ? <section className="portal-card"><p className="portal-empty">در ۷ روز آینده آزمونی برای این دانش‌آموز نیست.</p></section>
      : <div className="cp-exam-pdfs">
        {exams.map(exam => <article key={exam.id} className="portal-card cp-exam-pdf-card">
          <header>
            <div><h2>{exam.title}</h2><p>شروع: {formatExamSchedule(exam.startsAt)}</p></div>
            <span className="cp-exam-pdf-when">{daysUntilLabel(exam.startsAt)}</span>
          </header>
          <ul>
            {exam.booklets.map(booklet => <li key={booklet.booklet_id}>
              <div><strong>{booklet.booklet_title}</strong><span>{toPersianDigits(booklet.question_count)} سؤال</span></div>
              <a className="cp-exam-pdf-download" href={booklet.pdf_url} target="_blank" rel="noreferrer" download>دانلود PDF</a>
            </li>)}
          </ul>
        </article>)}
      </div>}
  </DashboardShell>;
}
