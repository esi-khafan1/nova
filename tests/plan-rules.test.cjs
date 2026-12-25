const assert = require("node:assert/strict");
const { checkPlanRules, applyRuleFix, rulesApply, subjectGroup, PLAN_RULES_ENABLED } = require("../lib/plan-rules.ts");

let n = 0;
const b = (day, subject, activityType, durationMinutes = 90, targetTestCount = null, extra = null) => ({ key: `k${n++}`, dayOfWeek: day, subject, chapter: "", activityType, durationMinutes, targetTestCount, extra });
const review = { review: { schedule: "spaced4", kind: "general", reading: true, practice: false } };

assert.equal(rulesApply(12, "experimental_sciences", "2026-12-26"), PLAN_RULES_ENABLED);
assert.equal(rulesApply(12, "experimental_sciences", "2026-12-23"), false);
assert.equal(rulesApply(11, "experimental_sciences", "2027-01-02"), false);
assert.equal(rulesApply(12, "mathematics", "2027-01-02"), false);
assert.equal(subjectGroup("زیست‌شناسی ۳"), "bio");
assert.equal(subjectGroup("ریاضی ۲"), "math");
assert.equal(subjectGroup("عربی زبان قرآن ۳"), "general");
assert.equal(subjectGroup("زمین‌شناسی"), null);

// A plan that follows every rule: 40 counted hours.
const good = [
  b(0, "زیست‌شناسی ۳", "lesson", 90), b(0, "زیست‌شناسی ۳", "practice_tests", 120, 60), b(0, "فارسی ۳", "lesson", 90, null, review),
  b(1, "فیزیک ۳", "offline_class", 180), b(1, "شیمی ۳", "lesson", 90), b(1, "شیمی ۳", "practice_tests", 90, 40),
  b(2, "فیزیک ۳", "notes", 90), b(2, "فیزیک ۳", "practice_tests", 90, 40), b(2, "ریاضی ۳", "lesson", 90), b(2, "ریاضی ۳", "practice_tests", 90, 30),
  b(3, "زیست‌شناسی ۳", "offline_class", 180), b(3, "شیمی ۳", "lesson", 90), b(3, "شیمی ۳", "practice_tests", 90, 20), b(3, "تعلیمات دینی ۳", "lesson", 90, null, review),
  b(4, "زیست‌شناسی ۳", "textbook_reading", 60), b(4, "زیست‌شناسی ۳", "practice_tests", 120, 30), b(4, "ریاضی ۳", "lesson", 90), b(4, "ریاضی ۳", "practice_tests", 90, 20),
  b(5, "ریاضی ۳", "exam", 60), b(5, "ریاضی ۳", "exam_analysis", 90), b(5, "ریاضی ۳", "exam_troubleshooting", 90), b(5, "شیمی ۳", "notes", 90), b(5, "شیمی ۳", "practice_tests", 90, 10), b(5, "زبان خارجی ۳", "lesson", 90, null, review),
  b(6, "فیزیک ۳", "lesson", 90), b(6, "فیزیک ۳", "practice_tests", 90, 20), b(6, "زیست‌شناسی ۳", "practice_tests", 120, 10), b(6, "ریاضی ۳", "notes", 60), b(6, "عربی زبان قرآن ۳", "lesson", 60, null, review),
];
const ok = checkPlanRules(good, true);
assert.deepEqual(ok.issues.map(i => i.id), [], JSON.stringify(ok.issues, null, 1) + JSON.stringify(ok.shares));
assert.ok(ok.tests >= 150);
assert.equal(checkPlanRules(good, false).issues.length, 0);

// Split offline, missing analysis/troubleshooting, missing review, too few tests.
const bad = [
  b(2, "شیمی ۳", "offline_class", 90), b(3, "شیمی ۳", "offline_class", 90),
  b(4, "فیزیک ۳", "exam", 60), b(1, "فارسی ۳", "lesson", 90),
  b(5, "آزمون شبیه‌ساز · گاج", "external_simulation_exam", 240),
];
const r = checkPlanRules(bad, true);
const ids = r.issues.map(i => i.id.split("-")[0]);
for (const id of ["offline", "analysis", "trouble", "review", "tests", "sim"]) assert.ok(ids.includes(id), id);
let items = bad;
const make = (day, base) => ({ key: `new${n++}`, dayOfWeek: day, subject: "", chapter: "", activityType: "lesson", durationMinutes: 90, targetTestCount: null, ...base });
for (const issue of r.issues) if (issue.fix) items = applyRuleFix(items, issue.fix.action, make, () => false);
const after = checkPlanRules(items, true).issues.map(i => i.id.split("-")[0]);
for (const id of ["offline", "analysis", "trouble", "review", "sim"]) assert.ok(!after.includes(id), `fixed ${id}`);
assert.equal(items.filter(i => i.activityType === "offline_class").every(i => i.dayOfWeek === 2), true);
assert.equal(items.length, bad.length + 2 + 4); // nothing removed
// A locked day is never used by a fix.
assert.equal(applyRuleFix(bad, { kind: "move", keys: ["x"], day: 2 }, make, () => true), bad);
console.log("plan-rules ok");
