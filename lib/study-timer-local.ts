// Offline-first focus timer (migration 272): every action is applied on the
// device at once and queued with the time it happened; study_timer_sync sends
// the queue later in order. The server applies the same rules and clamps the
// times, so this file only has to agree with it for what the student sees.
import type { TimerSession } from "@/lib/study-day-schedule";

export type TimerEventKind = "start" | "pause" | "presence_pause" | "resume" | "stop";
export type TimerEvent = {
  kind: TimerEventKind; session_id: string; at: string;
  item_id?: string | null; label?: string; planned_minutes?: number;
};

export const MAX_SYNC_EVENTS = 100;
const OVERTIME_MS = 30 * 60_000;
const LONG_PAUSE_MS = 20 * 60_000;

export function newSessionId(): string {
  const c = globalThis.crypto as Crypto | undefined;
  if (c?.randomUUID) return c.randomUUID();
  const b = new Uint8Array(16);
  if (c?.getRandomValues) c.getRandomValues(b); else for (let i = 0; i < 16; i++) b[i] = Math.floor(Math.random() * 256);
  b[6] = (b[6] & 0x0f) | 0x40; b[8] = (b[8] & 0x3f) | 0x80;
  const h = [...b].map(x => x.toString(16).padStart(2, "0")).join("");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20)}`;
}

const iso = (ms: number) => new Date(ms).toISOString();

/** Server sessions with the not-yet-synced events applied on top. */
export function applyEvents(sessions: TimerSession[], events: TimerEvent[], studyDay: string): TimerSession[] {
  let list = sessions.map(s => ({ ...s }));
  for (const e of events) {
    const at = Date.parse(e.at);
    if (!Number.isFinite(at)) continue;
    if (e.kind === "start") {
      if (list.some(s => s.id === e.session_id)) continue;
      list = list.map(s => s.ended_at ? s : { ...s, ended_at: s.paused_at ?? iso(Math.max(Date.parse(s.started_at), at)), paused_at: null, paused_by: null, end_reason: "student" as const });
      list.push({ id: e.session_id, item_id: e.item_id ?? null, label: e.label ?? "", study_day: studyDay, planned_minutes: e.planned_minutes ?? 45,
        started_at: e.at, paused_at: null, paused_seconds: 0, ended_at: null, end_reason: null, studied_seconds: 0, paused_by: null });
      continue;
    }
    const index = list.findIndex(s => s.id === e.session_id);
    if (index < 0) continue;
    const s = list[index];
    if (s.ended_at) continue;
    const pausedAt = s.paused_at ? Date.parse(s.paused_at) : null;
    const time = Math.max(at, Date.parse(s.started_at), pausedAt ?? 0);
    const cap = Date.parse(s.started_at) + s.planned_minutes * 60_000 + OVERTIME_MS + s.paused_seconds * 1000;
    let next: TimerSession = s;
    if (e.kind === "pause" || e.kind === "presence_pause") {
      if (pausedAt !== null) continue;
      next = time > cap ? { ...s, ended_at: iso(cap), end_reason: "auto_overtime" }
        : { ...s, paused_at: iso(time), paused_by: e.kind === "pause" ? "student" : "presence" };
    } else if (e.kind === "resume") {
      if (pausedAt === null) continue;
      next = time - pausedAt > LONG_PAUSE_MS ? { ...s, ended_at: s.paused_at, paused_at: null, paused_by: null, end_reason: "auto_pause" }
        : { ...s, paused_seconds: s.paused_seconds + Math.floor((time - pausedAt) / 1000), paused_at: null, paused_by: null };
    } else if (e.kind === "stop") {
      next = pausedAt !== null ? { ...s, ended_at: s.paused_at, paused_at: null, paused_by: null, end_reason: time - pausedAt > LONG_PAUSE_MS ? "auto_pause" : "student" }
        : time > cap ? { ...s, ended_at: iso(cap), end_reason: "auto_overtime" } : { ...s, ended_at: iso(time), end_reason: "student" };
    }
    list[index] = next;
  }
  return list;
}

export function readQueue(key: string): TimerEvent[] {
  try {
    const raw = JSON.parse(localStorage.getItem(key) ?? "[]");
    return Array.isArray(raw) ? raw.filter(e => e && typeof e.kind === "string" && typeof e.session_id === "string" && typeof e.at === "string") : [];
  } catch { return []; }
}

export function writeQueue(key: string, events: TimerEvent[]) {
  try { if (events.length) localStorage.setItem(key, JSON.stringify(events)); else localStorage.removeItem(key); } catch { /* storage full or blocked */ }
}
