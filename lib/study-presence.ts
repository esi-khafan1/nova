// Presence detection for the focus timer: pure rules, shared by the UI and tests.
// The camera and the model run only in the student's browser; nothing is uploaded.

/** Face gone this long (seconds) pauses the timer: near-instant, only enough
 *  to ignore a single missed frame (owner, 2026-12-16: no 1.5 s wait). */
export const AWAY_AFTER_SECONDS = 0.6;
/** Face seen again this long (seconds) resumes it. */
export const BACK_AFTER_SECONDS = 0.4;
/** The server accepts at most this much back-dating for a presence pause. */
export const MAX_AWAY_BACKDATE_SECONDS = 10;
/** How often the camera frame is checked (ms). */
export const PRESENCE_SAMPLE_MS = 200;

/** seated: a face has been seen steadily at least once this session. Until then an
 *  empty frame never pauses (a phone lying flat or a camera aimed away must not stop
 *  the timer the moment it starts; 2026-12-18 student report). */
export type PresenceTracker = { absentSince: number | null; presentSince: number | null; away: boolean; seated: boolean };
export const initialTracker = (): PresenceTracker => ({ absentSince: null, presentSince: null, away: false, seated: false });

export type PresenceEvent = { type: "none" } | { type: "away"; awaySeconds: number } | { type: "back" };

/** Feeds one observation (at ms) and says whether the student just left or came back.
 *  Both directions need a steady signal: a stray detection (a wall or poster
 *  briefly read as a face) never cancels an absence, and one missed frame
 *  never starts one. */
export function observePresence(state: PresenceTracker, seen: boolean, at: number): { state: PresenceTracker; event: PresenceEvent } {
  if (seen) {
    const presentSince = state.presentSince ?? at;
    const steady = at - presentSince >= BACK_AFTER_SECONDS * 1000;
    const seated = state.seated || steady;
    if (state.away && steady) return { state: { absentSince: null, presentSince, away: false, seated }, event: { type: "back" } };
    return { state: { absentSince: steady ? null : state.absentSince, presentSince, away: state.away, seated }, event: { type: "none" } };
  }
  if (!state.seated) return { state: { ...state, absentSince: null, presentSince: null }, event: { type: "none" } };
  const absentSince = state.absentSince ?? at;
  const next = { absentSince, presentSince: null, away: state.away, seated: true };
  if (!state.away && at - absentSince >= AWAY_AFTER_SECONDS * 1000) {
    const awaySeconds = Math.min(MAX_AWAY_BACKDATE_SECONDS, Math.ceil((at - absentSince) / 1000));
    return { state: { ...next, away: true }, event: { type: "away", awaySeconds } };
  }
  return { state: next, event: { type: "none" } };
}

/** Seconds the desk has been empty so far (0 while present). */
export function absentSeconds(state: PresenceTracker, at: number): number {
  return state.absentSince === null ? 0 : Math.max(0, Math.floor((at - state.absentSince) / 1000));
}
