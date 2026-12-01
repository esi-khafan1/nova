import test from "node:test";
import assert from "node:assert/strict";
import { addJalaliMonths, buildBudgetMonths, budgetMonthDays, elapsedBudgetDays, entryProgress, entrySeries, idealBudgetSeries, monthProgress, monthSeries, budgetSubjectLabel, visibleBudgetMonths, type BudgetEntry, type StudyBudget } from "../lib/study-budget";

test("months run from the chosen Jalali day to the same day next month", () => {
  // 9 Azar 1405 = 2026-11-30, 9 Ordibehesht 1406 = 2027-04-29
  const months = buildBudgetMonths("2026-11-30", "2027-04-29");
  assert.equal(months.length, 5);
  assert.deepEqual(months[0], { index: 0, starts_on: "2026-11-30", ends_on: "2026-12-29" }); // 9 Azar – 8 Dey
  assert.equal(months[1].starts_on, "2026-12-30"); // 9 Dey
  assert.equal(months[4].ends_on, "2027-04-28"); // 8 Ordibehesht
  for (let i = 1; i < months.length; i++) assert.equal(new Date(months[i].starts_on).getTime() - new Date(months[i - 1].ends_on).getTime(), 86400000);
});

test("day 31 clamps in 30-day months and returns to 31 later", () => {
  // 31 Shahrivar 1405 = 2026-09-22; +1 month → 30 Mehr 1405 = 2026-10-22
  assert.equal(addJalaliMonths("2026-09-22", 1), "2026-10-22");
  // 31 Farvardin 1405 = 2026-04-20; +2 months → 31 Khordad = 2026-06-21
  assert.equal(addJalaliMonths("2026-04-20", 2), "2026-06-21");
  // crossing the year: 9 Esfand 1405 (2027-02-28) + 1 → 9 Farvardin 1406 (2027-03-29)
  assert.equal(addJalaliMonths("2027-02-28", 1), "2027-03-29");
});

test("a partial last month ends the day before the end date; invalid ranges give no months", () => {
  const months = buildBudgetMonths("2026-11-30", "2027-01-10");
  assert.equal(months.length, 2);
  assert.equal(months[1].ends_on, "2027-01-09");
  assert.deepEqual(buildBudgetMonths("2026-11-30", "2026-11-30"), []);
  assert.deepEqual(buildBudgetMonths("2026-11-30", "2028-11-30"), []);
});

const entry = (overrides: Partial<BudgetEntry>): BudgetEntry => ({ id: "e", month_index: 0, kind: "subject", title: null, subject: "زیست‌شناسی ۳", grade: 12, chapters: [], done_chapters: [], target_tests: 0, target_minutes: 0, actual_minutes: 0, actual_tests: 0, ...overrides });

test("overall is the average of the measures that have targets, each capped at 100%", () => {
  const p = entryProgress(entry({ chapters: ["a", "b"], done_chapters: ["a"], target_tests: 100, actual_tests: 250, target_minutes: 600, actual_minutes: 300 }));
  assert.equal(p.tests, 1); assert.equal(p.hours, 0.5); assert.equal(p.chapters, 0.5);
  assert.ok(Math.abs((p.overall ?? 0) - 2 / 3) < 1e-9);
  const onlyHours = entryProgress(entry({ target_minutes: 120, actual_minutes: 60 }));
  assert.equal(onlyHours.tests, null); assert.equal(onlyHours.chapters, null); assert.equal(onlyHours.overall, 0.5);
  assert.equal(monthProgress([entry({ target_minutes: 100, actual_minutes: 100 }), entry({ target_tests: 10 })]), 0.5);
  assert.equal(monthProgress([]), null);
});

test("subject labels and hidden empty months", () => {
  assert.equal(budgetSubjectLabel("زیست‌شناسی ۳", 12), "زیست‌شناسی دوازدهم");
  assert.equal(budgetSubjectLabel("زمین‌شناسی", 11), "زمین‌شناسی (یازدهم)");
  const budget: StudyBudget = { id: "b", start_date: "2026-11-30", end_date: "2027-01-29", updated_at: "", viewer: "student",
    months: buildBudgetMonths("2026-11-30", "2027-01-29"), entries: [entry({ month_index: 1, target_tests: 5 })] };
  assert.deepEqual(visibleBudgetMonths(budget).map(m => m.index), [1]);
  assert.deepEqual(visibleBudgetMonths(null), []);
});

test("the student sees nothing when there is no budget or no target", async () => {
  const React = await import("react");
  const { renderToStaticMarkup } = await import("react-dom/server");
  const { StudyBudgetView } = await import("../components/dashboard/study-budget-view");
  const months = buildBudgetMonths("2026-11-30", "2027-01-29");
  const render = (budget: StudyBudget | null) => renderToStaticMarkup(React.createElement(StudyBudgetView, { budget, today: "2026-12-01", audience: "student" }));
  assert.equal(render(null), "");
  assert.equal(render({ id: "b", start_date: "2026-11-30", end_date: "2027-01-29", updated_at: "", viewer: "student", months, entries: [] }), "");
  const html = render({ id: "b", start_date: "2026-11-30", end_date: "2027-01-29", updated_at: "", viewer: "student", months,
    entries: [entry({ target_minutes: 600, actual_minutes: 300, chapters: ["فصل ۱"], done_chapters: [] })] });
  assert.match(html, /بودجهٔ آذر/);
  assert.match(html, /sb-hours/);
  assert.doesNotMatch(html, /sb-tests/); // no tests target → no tests number or line
  assert.doesNotMatch(html, /type="checkbox"/); // students cannot tick chapters
});

test("month days, elapsed days and the straight «مسیر هدف» line", () => {
  const month = { index: 0, starts_on: "2026-11-30", ends_on: "2026-12-29" };
  const days = budgetMonthDays(month);
  assert.equal(days.length, 30); assert.equal(days[0], "2026-11-30"); assert.equal(days[29], "2026-12-29");
  assert.equal(elapsedBudgetDays(month, "2026-11-29"), 0);
  assert.equal(elapsedBudgetDays(month, "2026-11-30"), 1);
  assert.equal(elapsedBudgetDays(month, "2026-12-01"), 2);
  assert.equal(elapsedBudgetDays(month, "2027-01-05"), 30);
  const ideal = idealBudgetSeries(30);
  assert.equal(ideal.length, 31); assert.equal(ideal[0], 0); assert.equal(ideal[30], 1); assert.equal(ideal[15], 0.5);
});

test("cumulative row series stops at today, carries days without ticks and ends on the card's totals", () => {
  const month = { index: 0, starts_on: "2026-11-30", ends_on: "2026-12-29" };
  const e = entry({ target_minutes: 600, actual_minutes: 330, target_tests: 100, actual_tests: 40,
    daily: [{ day: "2026-11-30", minutes: 60, tests: 0 }, { day: "2026-12-02", minutes: 300, tests: 30 }, { day: "2026-12-10", minutes: 330, tests: 40 }] });
  const s = entrySeries(e, month, "2026-12-03"); // 4 days elapsed; a later-dated tick counts at today's point
  assert.deepEqual(s.hours, [0, 0.1, 0.1, 0.5, 0.55]);
  assert.deepEqual(s.tests, [0, 0, 0, 0.3, 0.4]);
  const past = entrySeries(e, month, "2027-02-01");
  assert.equal(past.hours?.length, 31); assert.equal(past.hours?.[30], 0.55); assert.equal(past.hours?.[9], 0.5);
  // no target → no line; not started → no line; over target is capped at 100%
  assert.equal(entrySeries(entry({ target_minutes: 600 }), month, "2026-11-01").hours, null);
  assert.equal(entrySeries(entry({ target_minutes: 600 }), month, "2026-12-01").tests, null);
  assert.equal(entrySeries(entry({ target_tests: 10, actual_tests: 50, daily: [{ day: "2026-11-30", minutes: 0, tests: 50 }] }), month, "2026-11-30").tests?.[1], 1);
});

test("month line averages each row's hours/tests progress; chapter-only rows are left out", () => {
  const month = { index: 0, starts_on: "2026-11-30", ends_on: "2026-12-29" };
  const rows = [
    entry({ target_minutes: 100, actual_minutes: 100, daily: [{ day: "2026-11-30", minutes: 100, tests: 0 }] }),
    entry({ target_minutes: 100, target_tests: 10, actual_tests: 5, daily: [{ day: "2026-12-01", minutes: 0, tests: 5 }] }),
    entry({ chapters: ["فصل ۱"], done_chapters: ["فصل ۱"] }),
  ];
  assert.deepEqual(monthSeries(rows, month, "2026-12-01"), [0, 0.5, 0.625]);
  assert.equal(monthSeries([rows[2]], month, "2026-12-01"), null);
  assert.equal(monthSeries(rows, month, "2026-11-01"), null);
});

test("charts: labels per audience, no old label, no chart for months not started", async () => {
  const React = await import("react");
  const { renderToStaticMarkup } = await import("react-dom/server");
  const { StudyBudgetView } = await import("../components/dashboard/study-budget-view");
  const months = buildBudgetMonths("2026-11-30", "2027-01-29");
  const budget: StudyBudget = { id: "b", start_date: "2026-11-30", end_date: "2027-01-29", updated_at: "", viewer: "counselor", months,
    entries: [entry({ target_minutes: 600, actual_minutes: 300, target_tests: 50, actual_tests: 10, daily: [{ day: "2026-12-01", minutes: 300, tests: 10 }] })] };
  const render = (audience: "student" | "counselor", today: string) => renderToStaticMarkup(React.createElement(StudyBudgetView, { budget, today, audience }));
  const student = render("student", "2026-12-05");
  assert.equal((student.match(/<svg/g) ?? []).length, 2); // the month line + the row line
  assert.match(student, /مسیر هدف/); assert.match(student, /پیشرفت تو · ساعت/); assert.match(student, /پیشرفت تو · تست/);
  assert.match(student, />امروز</);
  assert.doesNotMatch(student, /پیشرفت دانش‌آموز/);
  const counselor = render("counselor", "2026-12-05");
  assert.match(counselor, /پیشرفت دانش‌آموز · ساعت/); assert.doesNotMatch(counselor, /پیشرفت تو/);
  const retiredLabel = new RegExp(["باید", "تا", "امروز"].join(" ")); // the old ideal-line label the owner retired
  for (const html of [student, counselor]) assert.doesNotMatch(html, retiredLabel);
  // the three numbers stay visible next to the chart
  assert.match(student, /sb-hours/); assert.match(student, /sb-tests/);
  // a month that has not started shows the numbers but no chart
  assert.doesNotMatch(render("student", "2026-11-01"), /<svg/);
});
