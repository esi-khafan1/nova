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
      // The RPC serves at most 6 rows per page; read pages until a short one (cap 10 pages).
      const supabase = createClient();
      const rows: HistoryRow[] = [];
      for (let page = 0; page < 10; page++) {
        const { data, error } = await supabase.rpc("counselor_student_exam_history", { target_student_id: studentId, page_offset: page * 6, page_size: 6 });
        if (!alive || error || !Array.isArray(data)) return;
        rows.push(...(data as HistoryRow[]));
        if (data.length < 6) break;
      }
      const next: ExtendableExams = {};
      for (const row of rows) {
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
