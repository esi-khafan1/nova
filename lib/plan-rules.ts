/** Plan-writing rules for grade 12 «تجربی» students (owner, 2026-12-25).
 * Pure checks used by the counselor editor; the same rules are enforced on the
 * server at publication (private.planner_validate_plan_rules, migration 281).
 * Keep both in sync. */

export type RuleGroup = "bio" | "phys" | "chem" | "math" | "general";
export type RuleBlock = {
  key: string; dayOfWeek: number; subject: string; chapter: string; activityType: string;
  durationMinutes: number; targetTestCount: number | null; extra?: Record<string, unknown> | null;
  locked?: boolean; completed?: boolean;
};
export type RuleFix =
  | { kind: "move"; keys: string[]; day: number }
  | { kind: "add"; afterKey: string; day: number; activityType: "exam_analysis" | "exam_troubleshooting"; subject: string; chapter: string }
  | { kind: "addMany"; afterKey: string; day: number; activityType: "exam_analysis"; subjects: string[] }
  | { kind: "review"; keys: string[] };
export type RuleIssue = { id: string; title: string; detail?: string; fix?: { label: string; action: RuleFix } };
export type ShareRow = { group: RuleGroup; label: string; percent: number; min: number; max: number; ok: boolean };
export type RuleReport = { applies: boolean; countedMinutes: number; shares: ShareRow[]; tests: number; issues: RuleIssue[]; passed: number };

/** Rules apply to weeks that start on or after this day (existing weeks are not re-judged). */
export const PLAN_RULES_FROM = "2026-12-26";
export const MIN_WEEKLY_TESTS = 150;
const TARGETS: Array<[RuleGroup, string, number]> = [["bio", "زیست", 23], ["phys", "فیزیک", 17], ["math", "ریاضی", 20], ["chem", "شیمی", 20], ["general", "عمومی", 15]];
const TOLERANCE = 5;
const NOT_COUNTED = new Set(["exam", "simulation_exam", "external_simulation_exam", "exam_analysis", "exam_troubleshooting", "makeup"]);
const DAYS = ["شنبه", "یکشنبه", "دوشنبه", "سه‌شنبه", "چهارشنبه", "پنجشنبه", "جمعه"];
const SPECIAL_SUBJECTS: Record<Exclude<RuleGroup, "general">, string> = { bio: "زیست‌شناسی ۳", phys: "فیزیک ۳", chem: "شیمی ۳", math: "ریاضی ۳" };

// Paused by the owner on 2026-12-25 (counselors had trouble). Set to true to turn the rules back on
// (and re-add the database check: supabase/rollbacks/284_pause_plan_rules.rollback.sql).
export const PLAN_RULES_ENABLED = false;

export function rulesApply(grade: number | null | undefined, field: string | null | undefined, weekStart: string) {
  return PLAN_RULES_ENABLED && grade === 12 && field === "experimental_sciences" && weekStart >= PLAN_RULES_FROM;
}

export function subjectGroup(subject: string): RuleGroup | null {
  const s = subject.trim();
  if (/^زیست‌شناسی( [۱۲۳])?$/.test(s)) return "bio";
  if (/^فیزیک( [۱۲۳])?$/.test(s)) return "phys";
  if (/^شیمی( [۱۲۳])?$/.test(s)) return "chem";
  if (/^ریاضی( [۱۲۳])?$/.test(s)) return "math";
  if (/^(فارسی|عربی زبان قرآن|تعلیمات دینی|زبان خارجی)( [۱۲۳])?$/.test(s)) return "general";
  return null;
}

const fa = (n: number) => n.toLocaleString("fa-IR", { useGrouping: false });
const pct = (n: number) => `${fa(Math.round(n))}٪`;
function hoursText(minutes: number) {
  const m = Math.max(15, Math.ceil(minutes / 15) * 15), h = Math.floor(m / 60), r = m % 60;
  return [h ? `${fa(h)} ساعت` : "", r ? `${fa(r)} دقیقه` : ""].filter(Boolean).join(" و ");
}
const isSpecial = (g: RuleGroup | null): g is Exclude<RuleGroup, "general"> => g !== null && g !== "general";
function hasReview(extra: Record<string, unknown> | null | undefined) {
  const r = extra?.review as Record<string, unknown> | undefined;
  return Boolean(r && typeof r === "object" && (r.reading === true || r.practice === true));
}

export function checkPlanRules(input: readonly RuleBlock[], applies: boolean): RuleReport {
  // Day order (stable) = the published snapshot's order, so the server matches boxes the same way.
  const blocks = [...input].sort((a, b) => a.dayOfWeek - b.dayOfWeek);
  const empty: RuleReport = { applies, countedMinutes: 0, shares: [], tests: 0, issues: [], passed: 0 };
  if (!applies) return empty;
  const issues: RuleIssue[] = [];
  let passed = 0;
  const pass = (ok: boolean) => { if (ok) passed++; return ok; };
  const byDay = (day: number) => blocks.filter(b => b.dayOfWeek === day);
  const groupOf = (b: RuleBlock) => subjectGroup(b.subject);

  // 1. Subject shares of the counted week.
  const counted = blocks.filter(b => !NOT_COUNTED.has(b.activityType));
  const total = counted.reduce((s, b) => s + b.durationMinutes, 0);
  const shares: ShareRow[] = TARGETS.map(([group, label, target]) => {
    const minutes = counted.filter(b => groupOf(b) === group).reduce((s, b) => s + b.durationMinutes, 0);
    const percent = total ? minutes * 100 / total : 0;
    const min = target - TOLERANCE, max = target + TOLERANCE;
    const ok = total > 0 && percent >= min - 1e-9 && percent <= max + 1e-9;
    if (pass(ok)) return { group, label, percent, min, max, ok };
    const lo = min / 100, hi = max / 100;
    const detail = percent < min
      ? `حدود ${hoursText((lo * total - minutes) / (1 - lo))} به ${label} اضافه کن.`
      : `حدود ${hoursText((minutes - hi * total) / (1 - hi))} از ${label} کم کن.`;
    issues.push({ id: `share-${group}`, title: `${label} ${pct(percent)} برنامه است؛ ${percent < min ? `حداقل ${pct(min)}` : `حداکثر ${pct(max)}`} لازم است.`, detail });
    return { group, label, percent, min, max, ok };
  });

  // 2. Weekly tests.
  const tests = blocks.filter(b => b.activityType === "practice_tests").reduce((s, b) => s + (b.targetTestCount ?? 0), 0);
  if (!pass(tests >= MIN_WEEKLY_TESTS)) issues.push({ id: "tests", title: `تست‌های هفته ${fa(tests)} تاست؛ حداقل ${fa(MIN_WEEKLY_TESTS)} لازم است.`, detail: `${fa(MIN_WEEKLY_TESTS - tests)} تست به باکس‌های تست‌زنی اضافه کن.` });

  // 3. An offline class stays on one day.
  const offline = new Map<string, RuleBlock[]>();
  for (const b of blocks) if (b.activityType === "offline_class") {
    const k = `${b.subject.trim()}|${b.chapter.trim()}`;
    offline.set(k, [...(offline.get(k) ?? []), b]);
  }
  let offlineOk = true;
  for (const parts of offline.values()) {
    const days = [...new Set(parts.map(p => p.dayOfWeek))].sort();
    if (days.length < 2) continue;
    offlineOk = false;
    const first = days[0], movable = parts.filter(p => p.dayOfWeek !== first && !p.locked && !p.completed);
    issues.push({
      id: `offline-${parts[0].key}`, title: `آفلاین کلاس ${parts[0].subject} در دو روز جداست`,
      detail: `${days.map(d => DAYS[d]).join(" و ")}؛ باید ۳ ساعت در یک روز باشد.`,
      ...(movable.length === parts.filter(p => p.dayOfWeek !== first).length ? { fix: { label: `یکی کن در ${DAYS[first]}`, action: { kind: "move" as const, keys: movable.map(p => p.key), day: first } } } : {}),
    });
  }
  pass(offlineOk);

  // 4. Lesson of a specialised subject is followed by tests of it the same day.
  let lessonOk = true;
  for (const b of blocks) {
    const g = groupOf(b);
    if (b.activityType !== "lesson" || !isSpecial(g)) continue;
    if (byDay(b.dayOfWeek).some(x => x.activityType === "practice_tests" && groupOf(x) === g)) continue;
    lessonOk = false;
    issues.push({ id: `lesson-${b.key}`, title: `بعد از مطالعه درسنامه ${b.subject} در ${DAYS[b.dayOfWeek]}، تست‌زنی همان درس نیست.`, detail: "زیرش یک باکس تست‌زنی از همان مبحث بگذار." });
  }
  pass(lessonOk);

  // 5. The day after an offline class.
  let afterOk = true;
  for (const b of blocks) {
    const g = groupOf(b);
    if (b.activityType !== "offline_class" || !isSpecial(g) || b.dayOfWeek >= 6) continue;
    const next = byDay(b.dayOfWeek + 1).filter(x => groupOf(x) === g);
    const tests = next.filter(x => x.activityType === "practice_tests");
    if (g === "bio") {
      const reading = next.filter(x => x.activityType === "textbook_reading");
      if (reading.some(x => x.durationMinutes >= 30 && x.durationMinutes <= 60) && tests.some(x => x.durationMinutes >= 90 && x.durationMinutes <= 150)) continue;
      afterOk = false;
      issues.push({ id: `after-${b.key}`, title: `روز بعد از آفلاین زیست (${DAYS[b.dayOfWeek + 1]}) کامل نیست.`, detail: "نیم تا یک ساعت خواندن کتاب درسی و بعد ۱٫۵ تا ۲٫۵ ساعت تست‌زنی همان مبحث لازم است." });
    } else {
      if (next.some(x => x.activityType === "notes") && tests.length) continue;
      afterOk = false;
      issues.push({ id: `after-${b.key}`, title: `روز بعد از آفلاین ${b.subject} (${DAYS[b.dayOfWeek + 1]}) کار روی جزوه و تست ندارد.`, detail: "کار روی جزوه و تست‌زنی همان درس را بگذار." });
    }
  }
  pass(afterOk);

  // 6. After an exam: analysis the same day; troubleshooting the same or next day.
  const usedA = new Set<string>(), usedT = new Set<string>();
  let analysisOk = true, troubleOk = true;
  for (const b of blocks) {
    if (b.activityType !== "exam") continue;
    const g = groupOf(b), same = (x: RuleBlock) => (g ? groupOf(x) === g : x.subject.trim() === b.subject.trim());
    const a = byDay(b.dayOfWeek).find(x => x.activityType === "exam_analysis" && x.durationMinutes >= 90 && same(x) && !usedA.has(x.key));
    if (a) usedA.add(a.key); else {
      analysisOk = false;
      issues.push({ id: `analysis-${b.key}`, title: `بعد از آزمون ${b.subject} در ${DAYS[b.dayOfWeek]}، باکس تحلیل آزمون یک‌ونیم ساعته نیست.`, fix: { label: "اضافه کن", action: { kind: "add", afterKey: b.key, day: b.dayOfWeek, activityType: "exam_analysis", subject: b.subject, chapter: b.chapter } } });
    }
    const t = [...byDay(b.dayOfWeek), ...(b.dayOfWeek < 6 ? byDay(b.dayOfWeek + 1) : [])].find(x => x.activityType === "exam_troubleshooting" && x.durationMinutes >= 90 && same(x) && !usedT.has(x.key));
    if (t) usedT.add(t.key); else {
      troubleOk = false;
      const day = b.dayOfWeek < 6 ? b.dayOfWeek + 1 : b.dayOfWeek;
      issues.push({ id: `trouble-${b.key}`, title: `رفع اشکال آزمون ${b.subject} باید همان روز آزمون یا روز بعدش باشد.`, fix: { label: `اضافه کن به ${DAYS[day]}`, action: { kind: "add", afterKey: b.key, day, activityType: "exam_troubleshooting", subject: b.subject, chapter: b.chapter } } });
    }
  }
  pass(analysisOk); pass(troubleOk);

  // 7. After a simulation exam: four analysis boxes (chem, phys, bio, math).
  let simOk = true;
  for (const b of blocks) {
    if (b.activityType !== "external_simulation_exam") continue;
    const later = blocks.filter(x => x.dayOfWeek >= b.dayOfWeek && x.activityType === "exam_analysis" && x.durationMinutes >= 90 && !usedA.has(x.key));
    const missing = (["chem", "phys", "bio", "math"] as const).filter(g => {
      const hit = later.find(x => groupOf(x) === g && !usedA.has(x.key));
      if (hit) usedA.add(hit.key);
      return !hit;
    });
    if (!missing.length) continue;
    simOk = false;
    const day = b.dayOfWeek < 6 ? b.dayOfWeek + 1 : b.dayOfWeek;
    issues.push({ id: `sim-${b.key}`, title: `بعد از آزمون شبیه‌ساز ${DAYS[b.dayOfWeek]}، ${fa(missing.length)} باکس تحلیل آزمون اختصاصی کم است.`, detail: `تحلیل ${missing.map(g => TARGETS.find(t => t[0] === g)![1]).join("، ")}، هر کدام یک‌ونیم ساعت.`, fix: { label: `اضافه کن به ${DAYS[day]}`, action: { kind: "addMany", afterKey: b.key, day, activityType: "exam_analysis", subjects: missing.map(g => SPECIAL_SUBJECTS[g]) } } });
  }
  pass(simOk);

  // 8. General subjects carry the review tick (not offline classes or exam boxes).
  const noReview = blocks.filter(b => groupOf(b) === "general" && !b.completed && !b.locked && !["offline_class", ...NOT_COUNTED].includes(b.activityType) && !hasReview(b.extra));
  if (!pass(!noReview.length)) issues.push({ id: "review", title: `${fa(noReview.length)} باکس درس عمومی تیک مرور ندارند.`, fix: { label: "تیک مرور را بزن", action: { kind: "review", keys: noReview.map(b => b.key) } } });

  return { applies, countedMinutes: total, shares, tests, issues, passed };
}

/** Apply a one-click fix to the editor's items. New boxes take a fresh key and
 * never land on a locked day; nothing is removed. */
export function applyRuleFix<T extends RuleBlock>(items: T[], fix: RuleFix, make: (day: number, base: Partial<T>) => T, lockedDay: (day: number) => boolean): T[] {
  if (fix.kind === "move") {
    if (lockedDay(fix.day)) return items;
    const moving = items.filter(i => fix.keys.includes(i.key)).map(i => ({ ...i, dayOfWeek: fix.day }));
    const rest = items.filter(i => !fix.keys.includes(i.key));
    const anchor = rest.map(i => i.dayOfWeek === fix.day).lastIndexOf(true);
    return anchor < 0 ? [...rest, ...moving] : [...rest.slice(0, anchor + 1), ...moving, ...rest.slice(anchor + 1)];
  }
  if (fix.kind === "review") return items.map(i => fix.keys.includes(i.key) ? { ...i, extra: { ...(i.extra ?? {}), review: { schedule: "spaced4", kind: "general", reading: true, practice: true } } } : i);
  const day = lockedDay(fix.day) ? -1 : fix.day;
  if (day < 0) return items;
  const subjects = fix.kind === "add" ? [fix.subject] : fix.subjects;
  const added = subjects.map(subject => make(day, { subject, chapter: fix.kind === "add" ? fix.chapter : "", activityType: fix.activityType, durationMinutes: 90, targetTestCount: null } as Partial<T>));
  const anchorIndex = items.findIndex(i => i.key === fix.afterKey);
  const sameDay = items.map((i, n) => (i.dayOfWeek === day ? n : -1)).filter(n => n >= 0);
  const at = anchorIndex >= 0 && items[anchorIndex].dayOfWeek === day ? anchorIndex + 1 : sameDay.length ? sameDay[0] : items.length;
  return [...items.slice(0, at), ...added, ...items.slice(at)];
}
