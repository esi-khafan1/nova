import { toPersianDigits } from "@/lib/persian-date";

export type ExamPdfRow = {
  exam_id: string; title: string; starts_at: string; ends_at: string;
  booklet_id: string; booklet_title: string; question_count: number;
  sort_order: number; pdf_url: string;
};
export type ExamPdfGroup = { id: string; title: string; startsAt: string; booklets: ExamPdfRow[] };

const tehranDay = (value: Date) => value.toLocaleDateString("en-CA", { timeZone: "Asia/Tehran" });

/** Calendar days from today to the exam's start, on the Tehran clock. */
export function daysUntilLabel(startsAt: string, now = new Date()) {
  const days = Math.round(
    (Date.parse(tehranDay(new Date(startsAt))) - Date.parse(tehranDay(now))) / 86_400_000,
  );
  if (days <= 0) return "امروز";
  if (days === 1) return "فردا";
  return `${toPersianDigits(days)} روز دیگر`;
}

export function groupExamPdfs(rows: ExamPdfRow[]): ExamPdfGroup[] {
  const exams = new Map<string, ExamPdfGroup>();
  for (const row of rows) {
    const exam = exams.get(row.exam_id) ?? { id: row.exam_id, title: row.title, startsAt: row.starts_at, booklets: [] };
    exam.booklets.push(row);
    exams.set(row.exam_id, exam);
  }
  return [...exams.values()];
}

