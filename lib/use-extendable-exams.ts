"use client";
import { useCallback, useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import type { ExtendableExams } from "@/components/dashboard/planner-week-grid";

type HistoryRow = { exam_id: string; attempt_id: string | null; can_extend: boolean; extension_id: string | null; extension_starts_at: string | null; extension_ends_at: string | null };

/** Missed exams of one student that the counselor can still extend. Read when the
 * plan opens and after an extension is saved; never polled. Failure shows nothing. */
export function useExtendableExams(studentId: string | undefined): { exams: ExtendableExams; reload: () => void } {
  const [exams, setExams] = useState<ExtendableExams>({});
  const [version, setVersion] = useState(0);
  useEffect(() => {
    setExams({});
    if (!studentId) return;
    let alive = true;
    void (async () => {
      const { data, error } = await createClient().rpc("counselor_student_exam_history", { target_student_id: studentId, page_offset: 0, page_size: 40 });
      if (!alive || error || !Array.isArray(data)) return;
      const next: ExtendableExams = {};
      for (const row of data as HistoryRow[]) {
        if (row.attempt_id || !row.can_extend) continue;
        next[row.exam_id] = row.extension_id && row.extension_starts_at && row.extension_ends_at ? { starts_at: row.extension_starts_at, ends_at: row.extension_ends_at } : null;
      }
      setExams(next);
    })().catch(() => {});
    return () => { alive = false; };
  }, [studentId, version]);
  const reload = useCallback(() => setVersion(v => v + 1), []);
  return { exams, reload };
}
