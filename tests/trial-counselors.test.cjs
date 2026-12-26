const assert = require("node:assert/strict");
const { parseTrialCounselors, trialPlanStatus, trialFieldLabel, trialStatusLabel } = require("../lib/trial-counselors.ts");
const rows = parseTrialCounselors([{ counselor_id: "c1", full_name: "کامیار ایزدی", since: "2026-11-08T20:13:00Z", students: [
  { student_id: "s1", full_name: "علیرضا کریمی", study_field: "mathematics", published_week_start: "2026-12-27", has_draft: true },
  { student_id: "s2", full_name: "فاطمه رحیمی", study_field: "experimental_sciences", published_week_start: null, has_draft: true },
  { student_id: "s3", full_name: "زهرا موسوی‌نیا", study_field: "experimental_sciences", published_week_start: null, has_draft: false },
] }]);
const [a, b, c] = rows[0].students;
assert.equal(trialPlanStatus(a), "published");
assert.equal(trialPlanStatus(b), "draft");
assert.equal(trialPlanStatus(c), "none");
assert.equal(trialStatusLabel(a), "منتشر شد، هفتهٔ ۶ دی");
assert.equal(trialStatusLabel(b), "پیش‌نویس، هنوز منتشر نکرده");
assert.equal(trialStatusLabel(c), "هنوز برنامه‌ای نساخته");
assert.equal(trialFieldLabel("mathematics"), "دوازدهم ریاضی");
assert.equal(trialFieldLabel("experimental_sciences"), "دوازدهم تجربی");
assert.throws(() => parseTrialCounselors({}));
assert.deepEqual(parseTrialCounselors([]), []);
console.log("trial-counselors ok");
