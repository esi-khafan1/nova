/**
 * Daily study schedule (برنامهٔ امروز من): arranges today's counselor boxes
 * between the student's wake time and the end of the day. Pure functions, no
 * AI and no I/O, so the same inputs always give the same plan.
 *
 * Rules agreed with the owner (2026-12-16):
 *  - boxes with a fixed time (linked designer exams, standalone exams, the
 *    student's own busy blocks, lunch/dinner) stay where they are; only
 *    flexible boxes are arranged, in the counselor's order;
 *  - a box is split evenly into parts of at most `partMax` minutes (default 90),
 *    rounded to 5 minutes: 180 → 90+90, 100 → 50+50, 200 → 70+65+65;
 *  - a break of `breakMinutes` follows every part; a fixed block right after a
 *    part counts as the rest instead;
 *  - a part that would run into a fixed block ends before it when at least
 *    `minPiece` minutes fit, and its remainder continues after the block;
 *  - the first part starts `startBuffer` minutes after waking;
 *  - re-planning during the day starts from now; done boxes are locked;
 *  - nothing is dropped silently: minutes that do not fit are returned in
 *    `overflow`, with the shorter-break and later-end options computed.
 */

export type ScheduleSettings = {
  wake: number; // minutes from midnight
  end: number; // minutes from midnight; a value <= wake means after midnight
  startBuffer: number;
  partMax: number;
  breakMinutes: number;
  meals: FixedBlock[];
  busy: FixedBlock[];
};

export type FlexibleTask = { id: string; label: string; minutes: number; itemId: string | null; tone: string };
export type FixedBlock = { id: string; label: string; start: number; end: number; kind: "exam" | "meal" | "busy" };

export type ScheduleEntry =
  | { kind: "study"; taskId: string; itemId: string | null; label: string; tone: string; start: number; end: number; part: number; parts: number }
  | { kind: "break"; start: number; end: number }
  | { kind: "fixed"; block: FixedBlock; start: number; end: number };

export type Schedule = {
  entries: ScheduleEntry[];
  overflow: { taskId: string; label: string; minutes: number }[];
  overflowMinutes: number;
  warnings: string[];
};

export const DEFAULT_SETTINGS: ScheduleSettings = {
  wake: 7 * 60,
  end: 22 * 60,
  startBuffer: 30,
  partMax: 90,
  breakMinutes: 30,
  meals: [
    { id: "lunch", label: "ناهار", start: 13 * 60, end: 14 * 60, kind: "meal" },
    { id: "dinner", label: "شام", start: 19 * 60 + 30, end: 20 * 60 + 30, kind: "meal" },
  ],
  busy: [],
};

const MIN_PIECE = 30;

export function parseClock(value: string): number | null {
  const match = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(value.trim());
  return match ? Number(match[1]) * 60 + Number(match[2]) : null;
}

export function formatClock(minutes: number): string {
  const m = ((Math.round(minutes) % 1440) + 1440) % 1440;
  return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;
}

/** Even split into parts of at most partMax minutes, in 5-minute units. */
export function splitMinutes(minutes: number, partMax = 90): number[] {
  const total = Math.max(0, Math.round(minutes));
  if (!total) return [];
  const max = Math.max(15, partMax);
  const count = Math.ceil(total / max);
  const units = Math.floor(total / 5);
  const rest = total % 5;
  if (units < count) return [total];
  const base = Math.floor(units / count);
  const extra = units % count;
  const parts = Array.from({ length: count }, (_, index) => (base + (index < extra ? 1 : 0)) * 5);
  parts[parts.length - 1] += rest;
  return parts;
}

/** The day's end on the same axis as wake (an end after midnight gets +1440). */
export function dayEnd(settings: Pick<ScheduleSettings, "wake" | "end">) {
  return settings.end <= settings.wake ? settings.end + 1440 : settings.end;
}

export function buildSchedule(input: {
  settings: ScheduleSettings;
  tasks: FlexibleTask[];
  fixed: FixedBlock[];
  now?: number | null;
}): Schedule {
  const { settings } = input;
  const end = dayEnd(settings);
  const warnings: string[] = [];
  const blocks = [...input.fixed, ...settings.busy, ...settings.meals]
    .filter(block => block.end > block.start)
    .sort((a, b) => a.start - b.start || a.end - b.end);

  for (const block of blocks) {
    if (block.kind === "meal") continue;
    if (block.start < settings.wake) warnings.push(`«${block.label}» قبل از ساعت بیداری است.`);
    if (block.end > end) warnings.push(`«${block.label}» بعد از پایان روز تمام می‌شود.`);
  }

  // Meals that overlap an exam or busy block move to right after it.
  const hard = blocks.filter(block => block.kind !== "meal");
  const placedBlocks: FixedBlock[] = [...hard];
  for (const meal of blocks.filter(block => block.kind === "meal")) {
    let start = meal.start;
    const length = meal.end - meal.start;
    let moved = true;
    while (moved) {
      moved = false;
      for (const other of placedBlocks) {
        if (start < other.end && start + length > other.start) { start = other.end; moved = true; }
      }
    }
    placedBlocks.push({ ...meal, start, end: start + length });
  }
  placedBlocks.sort((a, b) => a.start - b.start || a.end - b.end);

  const busyAt = (from: number) => placedBlocks.find(block => from >= block.start && from < block.end);
  const nextBlockAfter = (from: number) => placedBlocks.find(block => block.start >= from);

  let cursor = settings.wake + Math.max(0, settings.startBuffer);
  if (input.now != null) cursor = Math.max(cursor, Math.ceil(input.now / 5) * 5);

  const study: ScheduleEntry[] = [];
  const overflow: Schedule["overflow"] = [];
  for (const task of input.tasks) {
    const parts = splitMinutes(task.minutes, settings.partMax);
    let unplaced = 0;
    parts.forEach((length, index) => {
      let remaining = length;
      while (remaining > 0) {
        let blocking = busyAt(cursor);
        while (blocking) { cursor = blocking.end; blocking = busyAt(cursor); }
        if (cursor >= end) { unplaced += remaining; return; }
        const next = nextBlockAfter(cursor);
        const limit = Math.min(end, next ? next.start : end);
        const room = limit - cursor;
        if (room >= remaining) {
          study.push({ kind: "study", taskId: task.id, itemId: task.itemId, label: task.label, tone: task.tone, start: cursor, end: cursor + remaining, part: index + 1, parts: parts.length });
          cursor += remaining;
          remaining = 0;
        } else if (room >= Math.min(MIN_PIECE, remaining) && next && next.start < end) {
          study.push({ kind: "study", taskId: task.id, itemId: task.itemId, label: task.label, tone: task.tone, start: cursor, end: limit, part: index + 1, parts: parts.length });
          remaining -= room;
          cursor = next.end;
          continue;
        } else if (next && next.start < end) {
          cursor = next.end;
          continue;
        } else {
          if (room >= MIN_PIECE) {
            study.push({ kind: "study", taskId: task.id, itemId: task.itemId, label: task.label, tone: task.tone, start: cursor, end: limit, part: index + 1, parts: parts.length });
            remaining -= room;
            cursor = limit;
          }
          unplaced += remaining;
          return;
        }
        // Break after the part, unless a fixed block starts first.
        cursor += Math.max(0, settings.breakMinutes);
      }
    });
    if (unplaced > 0) overflow.push({ taskId: task.id, label: task.label, minutes: unplaced });
  }

  const entries: ScheduleEntry[] = [];
  const studySorted = study.sort((a, b) => a.start - b.start);
  studySorted.forEach((entry, index) => {
    entries.push(entry);
    const following = studySorted[index + 1];
    if (!following) return;
    const gapEnd = Math.min(following.start, entry.end + settings.breakMinutes);
    const blocked = placedBlocks.some(block => block.start < gapEnd && block.end > entry.end);
    if (!blocked && gapEnd > entry.end && following.start - entry.end <= settings.breakMinutes) {
      entries.push({ kind: "break", start: entry.end, end: gapEnd });
    }
  });
  for (const block of placedBlocks) {
    if (block.end <= settings.wake || block.start >= end) continue;
    entries.push({ kind: "fixed", block, start: block.start, end: block.end });
  }
  entries.sort((a, b) => a.start - b.start || (a.kind === "fixed" ? -1 : 1));
  const overflowMinutes = overflow.reduce((sum, item) => sum + item.minutes, 0);
  return { entries, overflow, overflowMinutes, warnings };
}

/** Options shown when minutes do not fit: shorter breaks, or a later end. */
export function overflowOptions(input: Parameters<typeof buildSchedule>[0]) {
  const base = buildSchedule(input);
  if (!base.overflowMinutes) return null;
  const shorter = buildSchedule({ ...input, settings: { ...input.settings, breakMinutes: Math.min(15, input.settings.breakMinutes) } });
  let laterEnd: number | null = null;
  for (let extra = 15; extra <= 240; extra += 15) {
    const end = (dayEnd(input.settings) + extra) % 1440;
    if (!buildSchedule({ ...input, settings: { ...input.settings, end } }).overflowMinutes) { laterEnd = end; break; }
  }
  return { shorterBreaksFits: shorter.overflowMinutes === 0, shorterBreaksOverflow: shorter.overflowMinutes, laterEnd };
}

/** Timer seconds as the server would count them at `nowMs`. */
export type TimerSession = {
  id: string; item_id: string | null; label: string; study_day: string; planned_minutes: number;
  started_at: string; paused_at: string | null; paused_seconds: number; ended_at: string | null;
  end_reason: "student" | "auto_overtime" | "auto_pause" | null; studied_seconds: number;
  paused_by?: "student" | "presence" | null; presence_pauses?: number; presence_away_seconds?: number;
};

export function sessionSeconds(session: TimerSession, nowMs: number): number {
  const start = Date.parse(session.started_at);
  const stop = session.ended_at ? Date.parse(session.ended_at) : session.paused_at ? Date.parse(session.paused_at) : nowMs;
  return Math.max(0, Math.floor((stop - start) / 1000) - session.paused_seconds);
}

export function formatTimer(seconds: number): string {
  const s = Math.max(0, Math.floor(seconds));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  const mm = String(m).padStart(2, "0");
  const ss = String(sec).padStart(2, "0");
  return h ? `${h}:${mm}:${ss}` : `${mm}:${ss}`;
}

/** Minutes of today's timer sessions per plan box. */
export function minutesByItem(sessions: TimerSession[], nowMs: number): Map<string, number> {
  const totals = new Map<string, number>();
  for (const session of sessions) {
    if (!session.item_id) continue;
    totals.set(session.item_id, (totals.get(session.item_id) ?? 0) + sessionSeconds(session, nowMs));
  }
  return new Map([...totals].map(([id, seconds]) => [id, Math.round(seconds / 60)]));
}
