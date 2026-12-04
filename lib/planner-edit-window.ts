/** Counselors may plan and edit up to this many days before today (Tehran).
 * Must match private.planner_edit_floor() in the database. */
export const PLANNER_PAST_EDIT_DAYS = 28;
/** First editable date (YYYY-MM-DD) for a Tehran "today" (YYYY-MM-DD). */
export function plannerEditFloor(today: string): string {
  const value = Date.parse(`${today}T00:00:00Z`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(today) || !Number.isFinite(value)) throw new Error("Invalid date");
  return new Date(value - PLANNER_PAST_EDIT_DAYS * 86400000).toISOString().slice(0, 10);
}
