"use server";

import { requireProfile } from "@/lib/auth";
import { getRequestUser } from "@/lib/supabase/request-auth";
import type { TimerSession } from "@/lib/study-day-schedule";

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export type TimerResult<T> = { ok: true; data: T } | { ok: false; error: "busy" | "denied" | "invalid" | "failed" | "offline" };

const OFFLINE = { ok: false, error: "offline" } as const;
/** Student check for timer actions. When Supabase is unreachable it reports
 *  "offline" instead of redirecting to sign-in (a network drop is not a sign-out). */
async function student() {
  const { unreachable } = await getRequestUser();
  if (unreachable) return null;
  // Free timer, focus and wake time for every student, active or not (migration 294).
  return requireProfile(["student"], true);
}

function failure(code: string | undefined): TimerResult<never> {
  if (code === "55006") return { ok: false, error: "busy" };
  if (code === "42501") return { ok: false, error: "denied" };
  if (code === "22023") return { ok: false, error: "invalid" };
  return { ok: false, error: code ? "failed" : "offline" };
}

export type TimerToday = { today: string; server_now: string; sessions: TimerSession[] };

/** Today's sessions; the RPC closes a stale timer first (auto-stop rules). */
export async function loadStudyTimerToday(): Promise<TimerResult<TimerToday>> {
  const auth = await student(); if (!auth) return OFFLINE; const { supabase } = auth;
  const { data, error } = await supabase.rpc("study_timer_today");
  return error ? failure(error.code) : { ok: true, data: data as TimerToday };
}

export async function startStudyTimer(itemId: string | null, label: string, plannedMinutes: number): Promise<TimerResult<TimerSession>> {
  const auth = await student(); if (!auth) return OFFLINE; const { supabase } = auth;
  const cleanLabel = String(label ?? "").trim().slice(0, 160);
  if ((itemId !== null && !uuid.test(itemId)) || !Number.isInteger(plannedMinutes) || plannedMinutes < 5 || plannedMinutes > 720 || (!itemId && !cleanLabel))
    return { ok: false, error: "invalid" };
  const { data, error } = await supabase.rpc("study_timer_start", {
    target_item_id: itemId, target_label: cleanLabel, target_planned_minutes: plannedMinutes,
  });
  return error ? failure(error.code) : { ok: true, data: data as TimerSession };
}

async function change(fn: "study_timer_pause" | "study_timer_resume" | "study_timer_stop", sessionId: string): Promise<TimerResult<TimerSession>> {
  const auth = await student(); if (!auth) return OFFLINE; const { supabase } = auth;
  if (!uuid.test(sessionId)) return { ok: false, error: "invalid" };
  const { data, error } = await supabase.rpc(fn, { target_session_id: sessionId });
  return error ? failure(error.code) : { ok: true, data: data as TimerSession };
}

export async function pauseStudyTimer(sessionId: string) { return change("study_timer_pause", sessionId); }
export async function resumeStudyTimer(sessionId: string) { return change("study_timer_resume", sessionId); }
export async function stopStudyTimer(sessionId: string) { return change("study_timer_stop", sessionId); }

/** Pause because the camera saw an empty desk; awaySeconds back-dates the pause (server caps it). */
export async function presencePauseStudyTimer(sessionId: string, awaySeconds: number): Promise<TimerResult<TimerSession>> {
  const auth = await student(); if (!auth) return OFFLINE; const { supabase } = auth;
  if (!uuid.test(sessionId) || !Number.isInteger(awaySeconds) || awaySeconds < 0 || awaySeconds > 10) return { ok: false, error: "invalid" };
  const { data, error } = await supabase.rpc("study_timer_presence_pause", { target_session_id: sessionId, away_seconds: awaySeconds });
  return error ? failure(error.code) : { ok: true, data: data as TimerSession };
}

const KINDS = new Set(["start", "pause", "presence_pause", "resume", "stop"]);
/** Offline-first timer: sends the queued events in order (migration 272). The server
 *  clamps every event time to [last change, now] and 12 hours back, and skips replays. */
export async function syncStudyTimer(events: unknown): Promise<TimerResult<TimerToday>> {
  if (!Array.isArray(events) || events.length === 0 || events.length > 100) return { ok: false, error: "invalid" };
  const clean = [];
  for (const raw of events) {
    const e = raw as Record<string, unknown>;
    if (!e || typeof e !== "object" || !KINDS.has(String(e.kind)) || typeof e.session_id !== "string" || !uuid.test(e.session_id)
      || typeof e.at !== "string" || !Number.isFinite(Date.parse(e.at))) return { ok: false, error: "invalid" };
    if (e.kind === "start") {
      const item = e.item_id ?? null;
      if ((item !== null && (typeof item !== "string" || !uuid.test(item))) || !Number.isInteger(e.planned_minutes)
        || (e.planned_minutes as number) < 5 || (e.planned_minutes as number) > 720) return { ok: false, error: "invalid" };
      clean.push({ kind: "start", session_id: e.session_id, at: e.at, item_id: item, label: String(e.label ?? "").trim().slice(0, 160), planned_minutes: e.planned_minutes });
    } else clean.push({ kind: e.kind, session_id: e.session_id, at: e.at });
  }
  const auth = await student(); if (!auth) return OFFLINE;
  const { data, error } = await auth.supabase.rpc("study_timer_sync", { events: clean });
  return error ? failure(error.code) : { ok: true, data: data as TimerToday };
}

export type WakeState = { today: string; today_minutes: number | null; last_minutes: number | null };

/** Today's recorded wake time and the latest one (migration 288). */
export async function loadWakeTime(): Promise<TimerResult<WakeState>> {
  const auth = await student(); if (!auth) return OFFLINE; const { supabase } = auth;
  const { data, error } = await supabase.rpc("student_wake_time_state");
  return error ? failure(error.code) : { ok: true, data: data as WakeState };
}

export async function saveWakeTime(minutes: number): Promise<TimerResult<WakeState>> {
  const auth = await student(); if (!auth) return OFFLINE; const { supabase } = auth;
  if (!Number.isInteger(minutes) || minutes < 0 || minutes > 1439) return { ok: false, error: "invalid" };
  const { data, error } = await supabase.rpc("student_set_wake_time", { target_minutes: minutes });
  return error ? failure(error.code) : { ok: true, data: data as WakeState };
}
