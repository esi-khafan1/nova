// Annual study budget (بودجه‌بندی سالانه): types, Jalali month boundaries and
// progress math shared by the student/counselor view and the counselor editor.
// Dates are stored as ISO (Gregorian) dates and shown in the Jalali calendar.
import { addDays, parseIsoDate, persianMonthNames, persianNumber, persianParts, toIsoDate } from "@/lib/persian-date";

export type BudgetKind = "subject" | "review";
export type BudgetMonth = { index: number; starts_on: string; ends_on: string };
export type BudgetEntry = {
  id: string; month_index: number; kind: BudgetKind; title: string | null; subject: string; grade: number;
  chapters: string[]; done_chapters: string[]; target_tests: number; target_minutes: number;
  actual_minutes: number; actual_tests: number;
};
export type StudyBudget = { id: string; start_date: string; end_date: string; updated_at: string; viewer: "student" | "counselor"; months: BudgetMonth[]; entries: BudgetEntry[] };
export type BudgetCatalogSubject = { subject: string; grade: number; chapters: string[] };

export const budgetMaxMonths = 16;
export const budgetMaxDays = 450;
const gradeNames: Record<number, string> = { 9: "نهم", 10: "دهم", 11: "یازدهم", 12: "دوازدهم" };
export const gradeName = (grade: number) => gradeNames[grade] ?? persianNumber.format(grade);

/** "زیست‌شناسی ۳" in grade 12 reads "زیست‌شناسی دوازدهم"; other names keep the grade beside them. */
export function budgetSubjectLabel(subject: string, grade: number) {
  const suffix = grade >= 10 ? String(grade - 9) : null;
  const normalized = subject.replace(/[۰-۹]/g, digit => String("۰۱۲۳۴۵۶۷۸۹".indexOf(digit)));
  if (suffix && normalized.endsWith(` ${suffix}`)) return `${subject.replace(/\s+[۰-۹0-9]+$/u, "")} ${gradeName(grade)}`;
  return `${subject} (${gradeName(grade)})`;
}

const key = (y: number, m: number, d: number) => y * 10000 + m * 100 + d;

/** Gregorian date of a Jalali day; the day must exist in that month. */
function fromJalali(year: number, month: number, day: number) {
  const anchor = parseIsoDate("2026-03-21"); // 1 Farvardin 1405
  let date = addDays(anchor, Math.round(((year - 1405) * 12 + (month - 1)) * 30.4369 + (day - 1)));
  const target = key(year, month, day);
  for (let step = 0; step < 60; step += 1) {
    const p = persianParts(date);
    const current = key(p.year, p.month, p.day);
    if (current === target) return date;
    date = addDays(date, current < target ? 1 : -1);
  }
  throw new Error("Invalid Jalali date");
}

function jalaliMonthLength(year: number, month: number) {
  const nextYear = month === 12 ? year + 1 : year;
  const nextMonth = month === 12 ? 1 : month + 1;
  return persianParts(addDays(fromJalali(nextYear, nextMonth, 1), -1)).day;
}

/** Same Jalali day-of-month `count` months later; clamps to the month's last day (31 Shahrivar + 1 → 30 Mehr). */
export function addJalaliMonths(iso: string, count: number) {
  const p = persianParts(parseIsoDate(iso));
  const total = p.month - 1 + count;
  const year = p.year + Math.floor(total / 12);
  const month = ((total % 12) + 12) % 12 + 1;
  return toIsoDate(fromJalali(year, month, Math.min(p.day, jalaliMonthLength(year, month))));
}

export const daysBetween = (from: string, to: string) => Math.round((parseIsoDate(to).getTime() - parseIsoDate(from).getTime()) / 86400000);

/**
 * Budget months run from the start date to the same Jalali day of the next
 * month (9 Azar → 9 Dey, the boundary day starting the next month). The end
 * date is the last boundary: the final month ends the day before it, and a
 * final month shorter than a full one is kept as a partial month.
 */
export function buildBudgetMonths(start: string, end: string): BudgetMonth[] {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(start) || !/^\d{4}-\d{2}-\d{2}$/.test(end) || end <= start || daysBetween(start, end) > budgetMaxDays) return [];
  const months: BudgetMonth[] = [];
  for (let index = 0; index < budgetMaxMonths; index += 1) {
    const startsOn = addJalaliMonths(start, index);
    if (startsOn >= end) break;
    const next = addJalaliMonths(start, index + 1);
    months.push({ index, starts_on: startsOn, ends_on: toIsoDate(addDays(parseIsoDate(next < end ? next : end), -1)) });
  }
  return months;
}

export function jalaliDayMonth(iso: string) {
  const p = persianParts(parseIsoDate(iso));
  return `${persianNumber.format(p.day)} ${persianMonthNames[p.month - 1]}`;
}
export function jalaliFull(iso: string) {
  const p = persianParts(parseIsoDate(iso));
  return `${persianNumber.format(p.day)} ${persianMonthNames[p.month - 1]} ${persianNumber.format(p.year)}`;
}
/** A budget month is named for the Jalali month it starts in ("بودجهٔ آذر"). */
export function budgetMonthName(month: BudgetMonth) {
  return persianMonthNames[persianParts(parseIsoDate(month.starts_on)).month - 1];
}
export const budgetMonthRange = (month: BudgetMonth) => `${jalaliDayMonth(month.starts_on)} تا ${jalaliDayMonth(month.ends_on)}`;

export type EntryProgress = { hours: number | null; tests: number | null; chapters: number | null; overall: number | null; done: number; total: number };
const ratio = (actual: number, target: number) => target > 0 ? Math.min(1, Math.max(0, actual / target)) : null;

/** Each measure exists only when the counselor set a target for it; overall is their average. */
export function entryProgress(entry: BudgetEntry): EntryProgress {
  const chapters = [...new Set(entry.chapters)];
  const done = chapters.filter(chapter => entry.done_chapters.includes(chapter)).length;
  const hours = ratio(entry.actual_minutes, entry.target_minutes);
  const tests = ratio(entry.actual_tests, entry.target_tests);
  const chapterRatio = chapters.length ? done / chapters.length : null;
  const present = [hours, tests, chapterRatio].filter((value): value is number => value !== null);
  return { hours, tests, chapters: chapterRatio, overall: present.length ? present.reduce((a, b) => a + b, 0) / present.length : null, done, total: chapters.length };
}

/** Month total: average of the overall progress of every row with a target. */
export function monthProgress(entries: BudgetEntry[]) {
  const values = entries.map(entry => entryProgress(entry).overall).filter((value): value is number => value !== null);
  return values.length ? values.reduce((a, b) => a + b, 0) / values.length : null;
}

export const hasBudgetTargets = (entry: Pick<BudgetEntry, "chapters" | "target_tests" | "target_minutes">) =>
  entry.chapters.length > 0 || entry.target_tests > 0 || entry.target_minutes > 0;

/** Months that have at least one row with a target, in order. Empty months are not shown. */
export function visibleBudgetMonths(budget: StudyBudget | null | undefined) {
  if (!budget) return [];
  return budget.months.filter(month => budget.entries.some(entry => entry.month_index === month.index && hasBudgetTargets(entry)));
}

export function defaultBudgetMonth(months: BudgetMonth[], today: string) {
  return months.find(month => month.starts_on <= today && today <= month.ends_on)
    ?? months.find(month => month.starts_on > today)
    ?? months[months.length - 1];
}

export const percentText = (value: number) => `${persianNumber.format(Math.round(value * 100))}٪`;
export function hoursText(minutes: number) {
  const hours = Math.floor(minutes / 60); const rest = Math.round(minutes % 60);
  if (!hours) return `${persianNumber.format(rest)} دقیقه`;
  return `${persianNumber.format(hours)} ساعت${rest ? ` و ${persianNumber.format(rest)} دقیقه` : ""}`;
}

export function parseStudyBudget(value: unknown): StudyBudget | null {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const budget = value as StudyBudget;
  if (typeof budget.id !== "string" || !Array.isArray(budget.months) || !Array.isArray(budget.entries)) return null;
  return budget;
}
