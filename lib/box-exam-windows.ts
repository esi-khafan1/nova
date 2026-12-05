/** Per-student start window of a floating exam reached through a planner box:
 * the box's own day at the exam's start and last-start times. */
export type BoxExamWindow = { exam_id: string; starts_at: string; ends_at: string };

export function boxWindowMap(rows: unknown) {
  return new Map(((Array.isArray(rows) ? rows : []) as BoxExamWindow[]).map((row) => [row.exam_id, row]));
}

/** Show each exam on the student's own box day; exams without a box keep their schedule. */
export function withBoxWindow<T extends { id: string; starts_at: string; start_window_ends_at: string | null }>(exam: T, windows: Map<string, BoxExamWindow>): T {
  const window = exam.start_window_ends_at ? windows.get(exam.id) : undefined;
  return window ? { ...exam, starts_at: window.starts_at, start_window_ends_at: window.ends_at } : exam;
}
