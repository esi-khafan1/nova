"use client";
import { chapterLabel } from "@/lib/review-chapters";
import "@/app/study-day.css";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { togglePlanItemCompletion } from "@/app/dashboard/actions";
import { loadStudyTimerToday, loadWakeTime, saveWakeTime, syncStudyTimer } from "@/app/dashboard/student/study-timer-actions";
import { WakeClockCard } from "@/components/dashboard/wake-clock-card";
import { isWakeMinutes } from "@/lib/wake-time";
import { MAX_SYNC_EVENTS, applyEvents, newSessionId, readQueue, writeQueue, type TimerEvent, type TimerEventKind } from "@/lib/study-timer-local";
import { PRESENCE_SAMPLE_MS, initialTracker, observePresence } from "@/lib/study-presence";
import {
  DEFAULT_SETTINGS, buildSchedule, formatClock, formatTimer, minutesByItem, overflowOptions, parseClock, sessionSeconds,
  type FixedBlock, type FlexibleTask, type ScheduleEntry, type ScheduleSettings, type TimerSession,
} from "@/lib/study-day-schedule";
import type { StudyCompletion, StudyItem } from "@/lib/student-planning";
import type { StudentPlanExam } from "@/lib/student-plan-exams";
import { otherDayHeading, otherDayPill, type OtherDay } from "@/lib/study-other-days";

const fa = (value: number) => value.toLocaleString("fa-IR");
const faClock = (minutes: number) => formatClock(minutes).replace(/\d/g, d => "۰۱۲۳۴۵۶۷۸۹"[Number(d)]);
const tones = ["blue", "green", "purple", "teal", "pink", "amber"];
const CAM_KEY = "nova.presence.camera.v1";
const BREAK_KEY = "nova-study-break";
const FREE_LENGTHS = [25, 45, 60, 90];
type PresenceStatus = "off" | "idle" | "loading" | "present" | "absent" | "away" | "error";

type Routine = { slot: 1 | 2; subject: string; duration: number | null };
type Saved = { settings: ScheduleSettings; anchor: { day: string; minutes: number } | null };

const tehranClock = new Intl.DateTimeFormat("en-US", { timeZone: "Asia/Tehran", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
function tehranMinutes(ms: number) {
  const parts = tehranClock.formatToParts(new Date(ms));
  const get = (type: string) => Number(parts.find(part => part.type === type)?.value ?? 0);
  return get("hour") * 60 + get("minute");
}

function readSaved(key: string): Saved {
  try {
    const raw = JSON.parse(localStorage.getItem(key) ?? "null");
    if (raw && typeof raw === "object" && raw.settings) return { settings: { ...DEFAULT_SETTINGS, ...raw.settings }, anchor: raw.anchor ?? null };
  } catch { /* corrupt storage falls back to defaults */ }
  return { settings: DEFAULT_SETTINGS, anchor: null };
}

export function StudyDayPlanner({ items, done, exams, dailyExams, routines, studentId, today, otherDays = [], onProgressSaved }: {
  items: StudyItem[];
  otherDays?: OtherDay[];
  done: Map<string, StudyCompletion>;
  exams: StudentPlanExam[];
  dailyExams: StudentPlanExam[];
  routines: Routine[];
  studentId: string;
  today: string;
  onProgressSaved?: (itemId: string, completed: boolean, count: number | null, minutes: number | null) => void;
}) {
  const storageKey = `nova-study-day:${studentId}`;
  const [saved, setSaved] = useState<Saved>({ settings: DEFAULT_SETTINGS, anchor: null });
  const [loadedSettings, setLoadedSettings] = useState(false);
  useEffect(() => { setSaved(readSaved(storageKey)); setLoadedSettings(true); }, [storageKey]);
  useEffect(() => { if (loadedSettings) localStorage.setItem(storageKey, JSON.stringify(saved)); }, [saved, loadedSettings, storageKey]);
  const settings = saved.settings;
  const setSettings = (patch: Partial<ScheduleSettings>) => setSaved(previous => ({ ...previous, settings: { ...previous.settings, ...patch } }));

  // Daily wake time (migration 288): asked once a day with the clock card, then kept
  // on the server so the counselor sees it. A failed load shows no card (silent).
  const [wakeAsk, setWakeAsk] = useState<number | null>(null);
  const wakeRecorded = useRef(false);
  const wakeTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  useEffect(() => {
    if (!loadedSettings) return;
    let alive = true;
    loadWakeTime().then(result => {
      if (!alive || !result.ok) return;
      if (isWakeMinutes(result.data.today_minutes)) { wakeRecorded.current = true; const wake = result.data.today_minutes; setSaved(previous => ({ ...previous, settings: { ...previous.settings, wake } })); }
      else setWakeAsk(isWakeMinutes(result.data.last_minutes) ? result.data.last_minutes : readSaved(storageKey).settings.wake);
    }).catch(() => { /* offline: no card */ });
    return () => { alive = false; };
  }, [loadedSettings, storageKey]);
  useEffect(() => () => { if (wakeTimer.current) clearTimeout(wakeTimer.current); }, []);
  async function recordWake(minutes: number) {
    try {
      const result = await saveWakeTime(minutes);
      if (!result.ok) return false;
      wakeRecorded.current = true;
      setSettings({ wake: minutes });
      setWakeAsk(null);
      return true;
    } catch { return false; }
  }
  function changeWake(minutes: number) {
    setSettings({ wake: minutes });
    if (!wakeRecorded.current) return;
    if (wakeTimer.current) clearTimeout(wakeTimer.current);
    wakeTimer.current = setTimeout(() => { saveWakeTime(minutes).catch(() => { /* retried on next change */ }); }, 800);
  }

  // Offline-first timer (migration 272): actions apply on the device at once and are
  // queued; the queue syncs silently in the background. No connection text in the UI.
  const queueKey = `nova-study-queue:${studentId}`;
  const [serverSessions, setServerSessions] = useState<TimerSession[]>([]);
  const [queue, setQueue] = useState<TimerEvent[]>([]);
  const queueRef = useRef<TimerEvent[]>([]);
  const setQueued = useCallback((next: TimerEvent[]) => { queueRef.current = next; writeQueue(queueKey, next); setQueue(next); }, [queueKey]);
  // Trusted clock: last server time plus a monotonic counter, so changing the
  // phone's clock does not move the timer (the server clamps event times too).
  const OFFSET_KEY = "nova-study-clock";
  const clockRef = useRef<{ server: number; perf: number } | null>(null);
  const clockNow = useCallback(() => {
    if (!clockRef.current) {
      const stored = Number(typeof localStorage === "undefined" ? NaN : localStorage.getItem(OFFSET_KEY));
      clockRef.current = { server: Date.now() + (Number.isFinite(stored) ? stored : 0), perf: performance.now() };
    }
    return clockRef.current.server + (performance.now() - clockRef.current.perf);
  }, []);
  const [nowMs, setNowMs] = useState(() => Date.now());
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [breakEnds, setBreakEnds] = useState<number | null>(null);
  const [confirmItem, setConfirmItem] = useState<string | null>(null);
  const [freeLabel, setFreeLabel] = useState("");
  const [showOther, setShowOther] = useState(false);
  const [otherTab, setOtherTab] = useState<"before" | "after">("before");
  const [freeLength, setFreeLength] = useState(45);
  const [showSettings, setShowSettings] = useState(false);

  const syncing = useRef(false);
  const accept = useCallback((data: { server_now: string; sessions: TimerSession[] }) => {
    const server = Date.parse(data.server_now);
    if (Number.isFinite(server)) {
      clockRef.current = { server, perf: performance.now() };
      try { localStorage.setItem(OFFSET_KEY, String(server - Date.now())); } catch { /* blocked storage */ }
    }
    setServerSessions(data.sessions ?? []);
  }, []);
  // Sends the queue when there is one, otherwise reads today's sessions. Offline: silent, retried later.
  const refresh = useCallback(async () => {
    if (syncing.current) return;
    syncing.current = true;
    try {
      const batch = queueRef.current.slice(0, MAX_SYNC_EVENTS);
      if (batch.length) {
        let result: Awaited<ReturnType<typeof syncStudyTimer>>;
        try { result = await syncStudyTimer(batch); } catch { return; }
        if (!result.ok && result.error === "offline") return;
        setQueued(queueRef.current.slice(batch.length));
        if (!result.ok) {
          setError(result.error === "busy" ? "یک تایمر دیگر روشن است؛ اول آن را تمام کن." : result.error === "denied" ? "این باکس برای امروز قابل ثبت نیست." : "ثبت تایمر انجام نشد؛ دوباره امتحان کن.");
        } else { setError(null); accept(result.data); }
        if (!result.ok || queueRef.current.length) { syncing.current = false; await refresh(); }
        return;
      }
      let result: Awaited<ReturnType<typeof loadStudyTimerToday>>;
      try { result = await loadStudyTimerToday(); } catch { return; }
      if (!result.ok) { if (result.error !== "offline") setError("وضعیت تایمر دریافت نشد؛ صفحه را تازه‌سازی کن."); return; }
      if (queueRef.current.length) return; // an action happened meanwhile; its sync brings fresh data
      setError(null); accept(result.data);
    } finally { syncing.current = false; }
  }, [accept, setQueued]);
  useEffect(() => {
    const saved = readQueue(queueKey);
    if (saved.length) { queueRef.current = saved; setQueue(saved); }
    refresh();
    const stored = Number(localStorage.getItem(BREAK_KEY));
    if (stored > Date.now()) setBreakEnds(stored);
    const poll = window.setInterval(refresh, 60_000);
    const retry = window.setInterval(() => { if (queueRef.current.length) refresh(); }, 15_000);
    const onVisible = () => { if (document.visibilityState === "visible") refresh(); };
    const onOnline = () => { refresh(); };
    document.addEventListener("visibilitychange", onVisible);
    window.addEventListener("online", onOnline);
    return () => { window.clearInterval(poll); window.clearInterval(retry); document.removeEventListener("visibilitychange", onVisible); window.removeEventListener("online", onOnline); };
  }, [refresh, queueKey]);
  useEffect(() => { const tick = window.setInterval(() => setNowMs(Date.now()), 1000); return () => window.clearInterval(tick); }, []);
  const serverNow = useMemo(() => clockNow(), [nowMs, queue, serverSessions, clockNow]); // eslint-disable-line react-hooks/exhaustive-deps
  const sessions = useMemo(() => applyEvents(serverSessions, queue, today), [serverSessions, queue, today]);
  /** Records one timer action on the device now and syncs it in the background. */
  const record = useCallback((kind: TimerEventKind, sessionId: string, extra?: Partial<TimerEvent>, at = clockNow()) => {
    setQueued([...queueRef.current, { kind, session_id: sessionId, at: new Date(at).toISOString(), ...extra }]);
    void refresh();
  }, [clockNow, refresh, setQueued]);

  const active = sessions.find(session => !session.ended_at) ?? null;
  const timerMinutes = useMemo(() => minutesByItem(sessions, serverNow), [sessions, serverNow]);

  // Presence detection is optional (owner, 2026-12-17). The first Start Focus asks once and the
  // choice is saved on this device. The row under the focus card turns it off or on at any time.
  const [camPref, setCamPref] = useState<"unset" | "on" | "off">("unset");
  useEffect(() => { const saved = localStorage.getItem(CAM_KEY); if (saved === "on" || saved === "off") setCamPref(saved); }, []);
  const [askCamera, setAskCamera] = useState<{ itemId: string | null; label: string; minutes: number } | null>(null);
  function chooseCamera(value: "on" | "off") { localStorage.setItem(CAM_KEY, value); setCamPref(value); }
  const presenceOn = camPref === "on";
  const [presence, setPresence] = useState<{ status: PresenceStatus }>({ status: "off" });
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const activeRef = useRef(active);
  const recordRef = useRef(record);
  recordRef.current = record;
  activeRef.current = active;
  const activeId = active?.id ?? null;
  useEffect(() => {
    if (!presenceOn) { setPresence({ status: "off" }); return; }
    if (!activeId || !videoRef.current) { setPresence({ status: "idle" }); return; }
    let cancelled = false;
    let camera: { seen(): boolean; close(): void } | null = null;
    let tick: number | undefined;
    let tracker = initialTracker();
    setPresence({ status: "loading" });
    import("@/lib/presence-camera").then(({ openPresenceCamera }) => openPresenceCamera(videoRef.current!)).then(opened => {
      if (cancelled) { opened.close(); return; }
      camera = opened;
      tick = window.setInterval(async () => {
        const session = activeRef.current;
        if (!camera || !session) return;
        let seen: boolean;
        try { seen = camera.seen(); } catch { setPresence({ status: "error" }); window.clearInterval(tick); return; }
        const now = Date.now();
        const result = observePresence(tracker, seen, now);
        tracker = result.state;
        // Applied on the device at once; the queue syncs on its own.
        if (result.event.type === "away" && !session.paused_at) {
          recordRef.current("presence_pause", session.id, undefined, clockNow() - result.event.awaySeconds * 1000);
        } else if (result.event.type === "back" && session.paused_by === "presence") {
          recordRef.current("resume", session.id);
        }
        setPresence(previous => { const status = tracker.away ? "away" : "present"; return previous.status === status ? previous : { status }; });
      }, PRESENCE_SAMPLE_MS);
    }).catch(() => { if (!cancelled) setPresence({ status: "error" }); });
    return () => { cancelled = true; window.clearInterval(tick); camera?.close(); };
  }, [presenceOn, activeId, clockNow]);

  // Auto-stop rules live on the server; ask it once the client sees a limit pass.
  const staleChecked = useRef<string | null>(null);
  useEffect(() => {
    if (!active) return;
    const overtime = !active.paused_at && sessionSeconds(active, serverNow) > (active.planned_minutes + 30) * 60;
    const longPause = active.paused_at && serverNow - Date.parse(active.paused_at) > 20 * 60_000;
    if ((overtime || longPause) && staleChecked.current !== active.id) { staleChecked.current = active.id; refresh(); }
  }, [active, serverNow, refresh]);

  // Fixed blocks: designer exams (linked boxes and standalone exams of today).
  const examById = useMemo(() => new Map(exams.map(exam => [exam.id, exam])), [exams]);
  const { tasks, fixed } = useMemo(() => {
    const fixedBlocks: FixedBlock[] = [];
    const flexible: FlexibleTask[] = [];
    const sorted = [...items].sort((a, b) => a.sort_order - b.sort_order);
    sorted.forEach((item, index) => {
      const linked = item.activity_type === "exam" && item.linked_exam_id ? examById.get(item.linked_exam_id) : undefined;
      if (linked) {
        const start = tehranMinutes(Date.parse(linked.starts_at));
        fixedBlocks.push({ id: item.id, label: linked.title || item.subject, start, end: start + linked.duration_minutes, kind: "exam" });
        return;
      }
      if (done.has(item.id)) return;
      const left = Math.max(0, item.duration_minutes - (timerMinutes.get(item.id) ?? 0));
      if (left < 5) return;
      flexible.push({ id: item.id, itemId: item.id, label: item.chapter ? `${item.subject}، ${chapterLabel(item.chapter, item.activity_type)}` : item.subject, minutes: left, tone: tones[index % tones.length] });
    });
    for (const exam of dailyExams) {
      const start = tehranMinutes(Date.parse(exam.starts_at));
      fixedBlocks.push({ id: `exam-${exam.id}`, label: exam.title, start, end: start + exam.duration_minutes, kind: "exam" });
    }
    routines.forEach(routine => {
      if (routine.duration && routine.duration >= 5) flexible.push({ id: `routine-${routine.slot}`, itemId: null, label: routine.subject, minutes: routine.duration, tone: "teal" });
    });
    return { tasks: flexible, fixed: fixedBlocks };
  }, [items, done, examById, dailyExams, routines, timerMinutes]);

  const anchor = saved.anchor?.day === today ? saved.anchor.minutes : null;
  const input = { settings, tasks, fixed, now: anchor };
  const schedule = useMemo(() => buildSchedule(input), [settings, tasks, fixed, anchor]); // eslint-disable-line react-hooks/exhaustive-deps
  const options = useMemo(() => schedule.overflowMinutes ? overflowOptions(input) : null, [schedule.overflowMinutes, settings, tasks, fixed, anchor]); // eslint-disable-line react-hooks/exhaustive-deps

  const nowMinutes = tehranMinutes(serverNow);
  const studyEntries = schedule.entries.filter((entry): entry is Extract<ScheduleEntry, { kind: "study" }> => entry.kind === "study");
  const nextEntry = studyEntries.find(entry => entry.end > nowMinutes) ?? studyEntries[0] ?? null;
  const plannedToday = items.filter(item => !(item.activity_type === "exam" && item.linked_exam_id)).reduce((sum, item) => sum + item.duration_minutes, 0);
  const studiedToday = Math.round(sessions.reduce((sum, session) => sum + sessionSeconds(session, serverNow), 0) / 60);
  const doneCount = items.filter(item => done.has(item.id)).length;

  function start(entry: { itemId: string | null; label: string; minutes: number }) {
    if (camPref === "unset" && localStorage.getItem(CAM_KEY) === null) { setAskCamera(entry); return; }
    return startNow(entry);
  }
  function answerCamera(value: "on" | "off") {
    const entry = askCamera; setAskCamera(null); chooseCamera(value);
    if (entry) void startNow(entry);
  }
  function startNow(entry: { itemId: string | null; label: string; minutes: number }) {
    localStorage.removeItem(BREAK_KEY); setBreakEnds(null); setConfirmItem(null);
    setError(null);
    record("start", newSessionId(), { item_id: entry.itemId, label: entry.label, planned_minutes: Math.max(5, Math.min(720, Math.round(entry.minutes))) });
  }
  function stop() {
    if (!active) return;
    const itemId = active.item_id;
    record("stop", active.id);
    const ends = Date.now() + settings.breakMinutes * 60_000;
    localStorage.setItem(BREAK_KEY, String(ends)); setBreakEnds(ends);
    if (itemId && !done.has(itemId)) setConfirmItem(itemId);
  }

  // Boxes of other days (migration 274): the timer may run on them; today stays the default.
  const otherDayOf = useMemo(() => {
    const map = new Map<string, OtherDay>();
    for (const day of otherDays) for (const item of day.items) map.set(item.id, day);
    return map;
  }, [otherDays]);
  const activeOtherDay = active?.item_id ? otherDayOf.get(active.item_id) : undefined;
  const shownOtherDays = otherDays.filter(day => otherTab === "before" ? day.offset < 0 : day.offset > 0)
    .sort((a, b) => otherTab === "before" ? b.offset - a.offset : a.offset - b.offset);
  const itemLabel = (item: StudyItem) => item.chapter ? `${item.subject}، ${chapterLabel(item.chapter, item.activity_type)}` : item.subject;

  const confirmTarget = confirmItem ? items.find(item => item.id === confirmItem) ?? otherDays.flatMap(day => day.items).find(item => item.id === confirmItem) : undefined;
  const [testCount, setTestCount] = useState("");
  async function saveCompletion() {
    if (!confirmTarget) return;
    const minutes = Math.max(1, Math.min(1440, timerMinutes.get(confirmTarget.id) ?? 0));
    const count = confirmTarget.activity_type === "practice_tests" && /^\d+$/.test(testCount) ? Math.min(5000, Math.max(1, Number(testCount))) : null;
    setBusy(true);
    const result = await togglePlanItemCompletion(confirmTarget.id, true, count, minutes).catch(() => null).finally(() => setBusy(false));
    if (result?.ok) { onProgressSaved?.(confirmTarget.id, true, count, minutes); setConfirmItem(null); setTestCount(""); }
    else setError("ثبت انجام باکس انجام نشد؛ دوباره امتحان کن.");
  }

  const breakLeft = breakEnds ? Math.max(0, Math.round((breakEnds - nowMs) / 1000)) : 0;
  const elapsed = active ? sessionSeconds(active, serverNow) : 0;
  const planned = active ? active.planned_minutes * 60 : 1;
  const ratio = active ? Math.min(1, elapsed / planned) : breakLeft ? 1 - breakLeft / Math.max(1, settings.breakMinutes * 60) : 0;
  const overtime = active ? elapsed - planned : 0;
  const R = 104, C = 2 * Math.PI * R;
  const angle = -Math.PI / 2 + ratio * 2 * Math.PI;

  const timeInput = (label: string, value: number, onChange: (minutes: number) => void) => (
    <label className="sd-time"><span>{label}</span><input type="time" value={formatClock(value)} onChange={event => { const parsed = parseClock(event.target.value); if (parsed !== null) onChange(parsed); }}/></label>
  );

  return <section className="sd-planner" aria-label="برنامهٔ امروز من و حالت تمرکز">
    {wakeAsk !== null && <WakeClockCard initialMinutes={wakeAsk} onSave={recordWake}/>}
    <div className="sd-strip">
      <div className="sd-heading"><h3>برنامهٔ امروز من</h3><p>باکس‌های مشاورت، چیده‌شده بین بیداری تا پایان روز</p></div>
      <div className="sd-controls">
        {timeInput("بیداری", settings.wake, changeWake)}
        {timeInput("پایان", settings.end, end => setSettings({ end }))}
        <button type="button" className="sd-replan" onClick={() => setSaved(previous => ({ ...previous, anchor: { day: today, minutes: tehranMinutes(serverNow) } }))}>دوباره بچین</button>
        <div className="sd-stat"><span>مطالعهٔ امروز</span><strong>{fa(studiedToday)} از {fa(plannedToday)} دقیقه</strong></div>
        <div className="sd-stat"><span>باکس‌ها</span><strong>{fa(doneCount)} از {fa(items.length)}</strong></div>
      </div>
    </div>
    {error && <p className="sd-error" role="alert">{error}</p>}
    {askCamera && <div className="sd-sheet-back" role="dialog" aria-modal="true" aria-labelledby="sd-sheet-title" dir="ltr">
      <div className="sd-sheet">
        <span className="sd-sheet-icon" aria-hidden="true"/>
        <strong id="sd-sheet-title">Presence Detection</strong>
        <p>Pauses the timer when you leave your desk and resumes when you sit back down.</p>
        <p className="sd-sheet-safe">No video is recorded or sent. It all stays on your device.</p>
        <button type="button" className="sd-primary sd-wide" onClick={() => answerCamera("on")}>Use Camera</button>
        <button type="button" className="sd-secondary sd-wide" onClick={() => answerCamera("off")}>Not now</button>
      </div>
    </div>}

    <div className="sd-grid">
      <div className="sd-focus-col">
      <div className="sd-focus" dir="ltr" aria-live="polite">
        <header><strong>FOCUS MODE</strong><span dir="rtl">{active ? active.label : breakLeft ? "استراحت" : nextEntry ? nextEntry.label : freeLabel || "تایمر آزاد"}</span></header>
        {activeOtherDay && <span className="sd-from" dir="rtl">{otherDayPill(activeOtherDay)}</span>}
        <div className="sd-ring">
          <svg viewBox="0 0 240 240" aria-hidden="true">
            <circle cx="120" cy="120" r={R} className="sd-ring-track"/>
            <circle cx="120" cy="120" r={R} className={`sd-ring-value${breakLeft && !active ? " is-break" : ""}`} strokeDasharray={C} strokeDashoffset={C * (1 - ratio)} transform="rotate(-90 120 120)"/>
            {(active || breakLeft > 0) && <circle cx={120 + R * Math.cos(angle)} cy={120 + R * Math.sin(angle)} r="9" className="sd-ring-dot"/>}
          </svg>
          <div className="sd-ring-text">
            <strong>{active ? (overtime > 0 ? `+${formatTimer(overtime)}` : formatTimer(elapsed)) : breakLeft ? formatTimer(breakLeft) : formatTimer((nextEntry ? nextEntry.end - nextEntry.start : freeLength) * 60)}</strong>
            <span>{active ? (active.paused_at ? (active.paused_by === "presence" ? "Away" : "Paused") : overtime > 0 ? "Overtime" : `of ${active.planned_minutes} min`) : breakLeft ? "Break" : "Ready"}</span>
          </div>
        </div>

        {active ? <div className="sd-actions">
          {active.paused_at
            ? <button type="button" className="sd-secondary" disabled={busy} onClick={() => record("resume", active.id)}>Resume</button>
            : <button type="button" className="sd-secondary" disabled={busy} onClick={() => record("pause", active.id)}>Pause</button>}
          <button type="button" className="sd-primary" disabled={busy} onClick={stop}>End Part</button>
        </div> : breakLeft ? <div className="sd-actions">
          <button type="button" className="sd-secondary" onClick={() => { localStorage.removeItem(BREAK_KEY); setBreakEnds(null); }}>Skip Break</button>
          {nextEntry && <button type="button" className="sd-primary" disabled={busy} onClick={() => start({ itemId: nextEntry.itemId, label: nextEntry.label, minutes: nextEntry.end - nextEntry.start })}>Start Next</button>}
        </div> : nextEntry ? <div className="sd-actions">
          <button type="button" className="sd-primary sd-wide" disabled={busy} onClick={() => start({ itemId: nextEntry.itemId, label: nextEntry.label, minutes: nextEntry.end - nextEntry.start })}>Start Focus</button>
        </div> : <div className="sd-free">
          <input dir="rtl" value={freeLabel} maxLength={80} placeholder="چه چیزی می‌خوانی؟" onChange={event => setFreeLabel(event.target.value)} aria-label="موضوع تایمر آزاد"/>
          <div className="sd-lengths" role="group" aria-label="Timer length">{FREE_LENGTHS.map(length => <button type="button" key={length} aria-pressed={freeLength === length} onClick={() => setFreeLength(length)}>{length} min</button>)}</div>
          <button type="button" className="sd-primary sd-wide" disabled={busy || !freeLabel.trim()} onClick={() => start({ itemId: null, label: freeLabel.trim(), minutes: freeLength })}>Start Focus</button>
        </div>}

        {confirmTarget ? <div className="sd-confirm" dir="rtl">
          <p>ثبت انجام «{confirmTarget.subject}» با {fa(timerMinutes.get(confirmTarget.id) ?? 0)} دقیقهٔ تایمر؟</p>
          {confirmTarget.activity_type === "practice_tests" && <label>تعداد تست<input inputMode="numeric" dir="ltr" value={testCount} onChange={event => setTestCount(event.target.value.replace(/[^\d]/g, "").slice(0, 4))}/></label>}
          <div><button type="button" className="sd-primary" disabled={busy} onClick={saveCompletion}>ثبت</button><button type="button" className="sd-secondary" onClick={() => setConfirmItem(null)}>بعداً</button></div>
        </div> : !active && breakLeft > 0 && nextEntry ? <p className="sd-next"><i/>UP NEXT <b>{nextEntry.end - nextEntry.start} min focus</b></p> : null}
        {active && <p className="sd-next"><i/>UP NEXT <b>{settings.breakMinutes} min break</b> <span>{formatClock(tehranMinutes(Date.parse(active.started_at) + (active.planned_minutes * 60 + active.paused_seconds) * 1000))}</span></p>}
      </div>
        <div className={`sd-camrow is-${presenceOn ? presence.status : "off"}`} dir="ltr">
          {presenceOn && <video ref={videoRef} className={`sd-cam${activeId ? "" : " is-idle"}`} muted playsInline aria-label="Camera preview"/>}
          <div className="sd-camrow-text">
            <span className={`sd-presence is-${presenceOn ? presence.status : "off"}`} role="status"><i aria-hidden="true"/>Presence Detection</span>
            <small>{!presenceOn ? "Camera off" : presence.status === "error" ? "Camera blocked · allow access" : activeId ? (presence.status === "away" ? "Away" : presence.status === "loading" ? "Starting camera…" : "Camera on") : "Starts with your focus session"}</small>
          </div>
          <button type="button" className="sd-cam-toggle" onClick={() => chooseCamera(presenceOn ? "off" : "on")}>{presenceOn ? "Turn off" : "Turn on"}</button>
        </div>
      </div>

      <div className="sd-schedule">
        <div className="sd-schedule-head"><h4>زمان‌بندی</h4><button type="button" onClick={() => setShowSettings(value => !value)} aria-expanded={showSettings}>تنظیمات</button></div>
        {showSettings && <div className="sd-settings">
          <label>طول هر پارت<select value={settings.partMax} onChange={event => setSettings({ partMax: Number(event.target.value) })}>{[45, 60, 75, 90, 120].map(value => <option key={value} value={value}>{fa(value)} دقیقه</option>)}</select></label>
          <label>استراحت بین پارت‌ها<select value={settings.breakMinutes} onChange={event => setSettings({ breakMinutes: Number(event.target.value) })}>{[10, 15, 20, 30].map(value => <option key={value} value={value}>{fa(value)} دقیقه</option>)}</select></label>
          <label>شروع بعد از بیداری<select value={settings.startBuffer} onChange={event => setSettings({ startBuffer: Number(event.target.value) })}>{[0, 15, 30, 45, 60].map(value => <option key={value} value={value}>{fa(value)} دقیقه</option>)}</select></label>
          {settings.meals.map((meal, index) => <div className="sd-block-row" key={meal.id}>
            <span>{meal.label}</span>
            {timeInput("از", meal.start, start => setSettings({ meals: settings.meals.map((m, i) => i === index ? { ...m, start, end: start + (m.end - m.start) } : m) }))}
            {timeInput("تا", meal.end, end => setSettings({ meals: settings.meals.map((m, i) => i === index && end > m.start ? { ...m, end } : m) }))}
          </div>)}
          <p className="sd-settings-title">زمان‌های مشغول (مدرسه، کلاس، جلسه)</p>
          {settings.busy.map((block, index) => <div className="sd-block-row" key={block.id}>
            <input value={block.label} maxLength={40} aria-label="عنوان" onChange={event => setSettings({ busy: settings.busy.map((b, i) => i === index ? { ...b, label: event.target.value } : b) })}/>
            {timeInput("از", block.start, start => setSettings({ busy: settings.busy.map((b, i) => i === index ? { ...b, start, end: Math.max(start + 15, b.end) } : b) }))}
            {timeInput("تا", block.end, end => setSettings({ busy: settings.busy.map((b, i) => i === index && end > b.start ? { ...b, end } : b) }))}
            <button type="button" className="sd-remove" onClick={() => setSettings({ busy: settings.busy.filter((_, i) => i !== index) })}>حذف</button>
          </div>)}
          <button type="button" className="sd-add" onClick={() => setSettings({ busy: [...settings.busy, { id: `busy-${Date.now()}`, label: "مدرسه", start: 7 * 60 + 30, end: 13 * 60, kind: "busy" }] })}>افزودن زمان مشغول</button>
        </div>}

        {schedule.warnings.map(warning => <p key={warning} className="sd-warning">{warning}</p>)}
        {schedule.overflowMinutes > 0 && <div className="sd-overflow" role="status">
          <p>{fa(schedule.overflowMinutes)} دقیقه از باکس‌های امروز جا نشد: {schedule.overflow.map(item => item.label).join("، ")}</p>
          <div>
            {options && settings.breakMinutes > 15 && <button type="button" onClick={() => setSettings({ breakMinutes: 15 })}>استراحت‌ها ۱۵ دقیقه{options.shorterBreaksFits ? "" : ` (${fa(options.shorterBreaksOverflow)} دقیقه باز هم جا نمی‌شود)`}</button>}
            {options?.laterEnd != null && <button type="button" onClick={() => setSettings({ end: options.laterEnd! })}>پایان روز {faClock(options.laterEnd)}</button>}
          </div>
        </div>}

        {!items.length && !dailyExams.length && <p className="sd-empty">امروز برنامه‌ای از مشاور نداری؛ با تایمر آزاد هم زمان مطالعه‌ات ثبت می‌شود.</p>}
        <ol className="sd-list">
          {schedule.entries.map(entry => {
            if (entry.kind === "break") return <li key={`b-${entry.start}`} className="sd-row is-rest"><span>استراحت</span><time>{faClock(entry.start)} – {faClock(entry.end)}</time></li>;
            if (entry.kind === "fixed") return <li key={`f-${entry.block.id}-${entry.start}`} className={`sd-row is-${entry.block.kind}`}><div><strong>{entry.block.label}</strong>{entry.block.kind === "exam" && <small>ساعت ثابت</small>}</div><time>{faClock(entry.start)} – {faClock(entry.end)}</time></li>;
            const running = active && active.item_id === entry.itemId && active.label === entry.label;
            const now = !active && entry.start <= nowMinutes && entry.end > nowMinutes;
            const timed = entry.itemId ? timerMinutes.get(entry.itemId) ?? 0 : 0;
            return <li key={`s-${entry.taskId}-${entry.start}`} className={`sd-row is-study tone-${entry.tone}${running ? " is-running" : ""}`}>
              <div><strong>{entry.label}{entry.parts > 1 ? `، پارت ${fa(entry.part)}` : ""}</strong><small>{fa(entry.end - entry.start)} دقیقه{timed ? ` · ${fa(timed)} دقیقه با تایمر` : ""}</small></div>
              {running ? <span className="sd-badge is-live">در حال مطالعه</span> : now ? <span className="sd-badge is-now">الان</span> : null}
              {!active && <button type="button" className="sd-start" disabled={busy} onClick={() => start({ itemId: entry.itemId, label: entry.label, minutes: entry.end - entry.start })}>شروع</button>}
              <time>{faClock(entry.start)} – {faClock(entry.end)}</time>
            </li>;
          })}
        </ol>
        {otherDays.length > 0 && <div className="sd-other">
          <button type="button" className="sd-other-toggle" aria-expanded={showOther} onClick={() => setShowOther(value => !value)}>باکس‌های روزهای دیگر<i aria-hidden="true"/></button>
          {showOther && <>
            <div className="sd-tabs" role="tablist">
              <button type="button" role="tab" aria-selected={otherTab === "before"} onClick={() => setOtherTab("before")}>روزهای قبل</button>
              <button type="button" role="tab" aria-selected={otherTab === "after"} onClick={() => setOtherTab("after")}>روزهای بعد</button>
            </div>
            {shownOtherDays.length ? shownOtherDays.map(day => <div key={day.date} className="sd-other-day">
              <h5>{otherDayHeading(day)}</h5>
              <ol className="sd-list">{day.items.map((item, index) => {
                const running = active?.item_id === item.id;
                return <li key={item.id} className={`sd-row is-study tone-${tones[index % tones.length]}${running ? " is-running" : ""}`}>
                  <div><strong>{itemLabel(item)}</strong><small>{item.activity_type === "exam" ? (day.offset < 0 ? "انجام نشده" : "") : `${fa(item.duration_minutes)} دقیقه${day.offset < 0 ? " · انجام نشده" : ""}`}</small></div>
                  {running ? <span className="sd-badge is-live">در حال مطالعه</span> : null}
                  {!active && <button type="button" className="sd-start" disabled={busy} onClick={() => start({ itemId: item.id, label: itemLabel(item), minutes: Math.min(item.duration_minutes, settings.partMax) })}>شروع</button>}
                </li>;
              })}</ol>
            </div>) : <p className="sd-empty">باکسی برای این روزها نیست.</p>}
          </>}
        </div>}
        {doneCount > 0 && <p className="sd-done-note">{fa(doneCount)} باکسِ انجام‌شده قفل است و دوباره چیده نمی‌شود.</p>}
      </div>
    </div>
  </section>;
}
