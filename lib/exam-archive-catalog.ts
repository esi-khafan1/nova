import { studyCatalog } from "@/lib/study-catalog";

const books = Object.values(studyCatalog).flatMap(byGrade => Object.values(byGrade).flat());

/** Every subject in the study catalog, for the archive subject picker. */
export const archiveSubjects: string[] = [...new Set(books.map(book => book.subject))];

/** Chapters of a subject across every field and grade that teaches it. */
export function archiveChapters(subject: string): string[] {
  return [...new Set(books.filter(book => book.subject === subject).flatMap(book => book.chapters))];
}

/** Optional difficulty of an archived exam. */
export const archiveLevels = ["آسان", "متوسط", "سخت"] as const;
