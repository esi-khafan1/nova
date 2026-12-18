const assert = require('node:assert');
const fs = require('node:fs');
const vm = require('node:vm');
const ts = require('typescript');
const mod = { exports: {} };
vm.runInNewContext(ts.transpileModule(fs.readFileSync('lib/study-day-schedule.ts', 'utf8'), {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
}).outputText, { module: mod, exports: mod.exports, Date, Math, Number, String, Map });
const { splitMinutes, buildSchedule, overflowOptions, DEFAULT_SETTINGS, formatClock, parseClock, formatTimer, sessionSeconds, minutesByItem } = mod.exports;

assert.deepEqual(splitMinutes(180), [90, 90]);
assert.deepEqual(splitMinutes(100), [50, 50]);
assert.deepEqual(splitMinutes(200), [70, 65, 65]);
assert.deepEqual(splitMinutes(45), [45]);
assert.deepEqual(splitMinutes(90), [90]);
assert.deepEqual(splitMinutes(93), [45, 48], 'Odd minutes stay on the last part.');
assert.equal(parseClock('07:30'), 450); assert.equal(parseClock('25:00'), null); assert.equal(formatClock(1500), '01:00');

const task = (id, minutes) => ({ id, label: id, minutes, itemId: id, tone: 'blue' });
const view = s => s.entries.map(e => `${e.kind === 'study' ? e.label + e.part : e.kind === 'break' ? 'break' : e.block.id} ${formatClock(e.start)}-${formatClock(e.end)}`);

// The mockup's day: wake 7, end 22, biology 180, chemistry 90.
const day = buildSchedule({ settings: DEFAULT_SETTINGS, tasks: [task('bio', 180), task('chem', 90)], fixed: [] });
assert.deepEqual(view(day), [
  'bio1 07:30-09:00', 'break 09:00-09:30', 'bio2 09:30-11:00', 'break 11:00-11:30', 'chem1 11:30-13:00',
  'lunch 13:00-14:00', 'dinner 19:30-20:30',
]);
assert.equal(day.overflowMinutes, 0);

// A part that runs into an exam ends before it; the rest continues after.
const exam = { id: 'exam', label: 'آزمون', start: 10 * 60, end: 11 * 60, kind: 'exam' };
const split = buildSchedule({ settings: DEFAULT_SETTINGS, tasks: [task('bio', 180)], fixed: [exam] });
assert.deepEqual(view(split).slice(0, 5), ['bio1 07:30-09:00', 'break 09:00-09:30', 'bio2 09:30-10:00', 'exam 10:00-11:00', 'bio2 11:00-12:00']);

// A lunch that collides with an exam moves after the exam.
const lunchExam = buildSchedule({ settings: DEFAULT_SETTINGS, tasks: [], fixed: [{ ...exam, start: 12 * 60 + 30, end: 13 * 60 + 30 }] });
assert.deepEqual(view(lunchExam).slice(0, 2), ['exam 12:30-13:30', 'lunch 13:30-14:30']);

// School as a busy block: study starts after it.
const school = buildSchedule({ settings: { ...DEFAULT_SETTINGS, busy: [{ id: 'school', label: 'مدرسه', start: 7 * 60 + 30, end: 13 * 60, kind: 'busy' }] }, tasks: [task('bio', 90)], fixed: [] });
assert.deepEqual(view(school).slice(0, 3), ['school 07:30-13:00', 'lunch 13:00-14:00', 'bio1 14:00-15:30']);

// Re-planning from now (10:07) starts at 10:10.
const later = buildSchedule({ settings: DEFAULT_SETTINGS, tasks: [task('chem', 60)], fixed: [], now: 10 * 60 + 7 });
assert.equal(view(later)[0], 'chem1 10:10-11:10');

// Nothing is dropped silently.
const tight = { ...DEFAULT_SETTINGS, wake: 18 * 60, end: 22 * 60 };
const over = buildSchedule({ settings: tight, tasks: [task('bio', 180), task('chem', 90)], fixed: [] });
assert.ok(over.overflowMinutes > 0);
const total = over.entries.filter(e => e.kind === 'study').reduce((s, e) => s + e.end - e.start, 0);
assert.equal(total + over.overflowMinutes, 270, 'Placed + overflow equals every planned minute.');
const options = overflowOptions({ settings: tight, tasks: [task('bio', 180), task('chem', 90)], fixed: [] });
assert.ok(options && options.laterEnd !== null);
assert.equal(buildSchedule({ settings: { ...tight, end: options.laterEnd }, tasks: [task('bio', 180), task('chem', 90)], fixed: [] }).overflowMinutes, 0);

// A day that ends after midnight.
const night = buildSchedule({ settings: { ...DEFAULT_SETTINGS, wake: 14 * 60, end: 60, meals: [] }, tasks: [task('bio', 90)], fixed: [] });
assert.equal(view(night)[0], 'bio1 14:30-16:00');

// Warnings for blocks outside the day.
assert.equal(buildSchedule({ settings: DEFAULT_SETTINGS, tasks: [], fixed: [{ ...exam, start: 6 * 60, end: 6 * 60 + 30 }] }).warnings.length, 1);

// Timer arithmetic excludes pauses.
const t0 = Date.parse('2026-12-16T06:00:00Z');
const running = { id: 's', item_id: 'bio', label: 'bio', study_day: '2026-12-16', planned_minutes: 90, started_at: new Date(t0).toISOString(), paused_at: null, paused_seconds: 300, ended_at: null, end_reason: null, studied_seconds: 0 };
assert.equal(sessionSeconds(running, t0 + 3600_000), 3300);
assert.equal(sessionSeconds({ ...running, paused_at: new Date(t0 + 1800_000).toISOString() }, t0 + 3600_000), 1500);
assert.equal(formatTimer(3248), '54:08'); assert.equal(formatTimer(3725), '1:02:05');
assert.equal(minutesByItem([running, { ...running, id: 'x', item_id: null }], t0 + 3600_000).get('bio'), 55);
console.log('study-day-schedule ok');

// Wiring and security of the timer (migration 267).
const sql = fs.readFileSync('supabase/migrations/267_study_timer_sessions.sql', 'utf8');
for (const fn of ['study_timer_today()', 'study_timer_start(uuid, text, integer)', 'study_timer_pause(uuid)', 'study_timer_resume(uuid)', 'study_timer_stop(uuid)', 'study_timer_item_totals(uuid)']) {
  assert.ok(sql.includes(`revoke all on function public.${fn} from public, anon;`), `${fn} is revoked from anon.`);
  assert.ok(sql.includes(`grant execute on function public.${fn} to authenticated;`), `${fn} is granted to authenticated.`);
}
assert.match(sql, /alter table private\.study_sessions enable row level security/);
assert.match(sql, /study_sessions_one_active_idx[^;]+where ended_at is null/);
assert.doesNotMatch(sql, /\bdelete\s+from\b/i, 'The timer never deletes data.');
assert.ok(fs.existsSync('supabase/rollbacks/267_study_timer_sessions.rollback.sql'));
const panel = fs.readFileSync('components/dashboard/student-planning-panel.tsx', 'utf8');
assert.match(panel, /audience==="student"&&studentId&&date===today&&<StudyDayBoundary><StudyDayPlanner/, 'Only the student sees the planner, only for today.');
const planner = fs.readFileSync('components/dashboard/study-day-planner.tsx', 'utf8');
assert.match(planner, /togglePlanItemCompletion\(confirmTarget\.id, true/, 'Completion is saved only from the confirm step.');
assert.doesNotMatch(planner, /#(?:6b7280|9ca3af|d1d5db|e5e7eb|4b5563|374151|808080|999|ccc)\b/i);
const css = fs.readFileSync('app/study-day.css', 'utf8');
assert.doesNotMatch(css, /gr[ae]y|#(?:6b7280|9ca3af|d1d5db|e5e7eb|4b5563|374151|808080|999999|cccccc)\b/i, 'No gray in the UI.');
console.log('study-timer wiring ok');
