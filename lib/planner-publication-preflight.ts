import { plannerGridFromPlan, plannerSnapshotFromEditor, type PlannerEditorGrid, type PublishedPlannerExtras } from "./planner-plan-adapter";
import { restorePlannerDraft } from "./planner-draft-restore";
import type { PlannerDraftContext } from "./planner-draft-session";
import type { CounselorWeeklyPlan } from "../components/dashboard/weekly-plan-builder";

export type PlannerEditorSnapshot = ReturnType<typeof plannerSnapshotFromEditor>;
export type FreshPlannerState = {
  today: string;
  plan: CounselorWeeklyPlan | null;
  planUpdatedAt: string | null;
  completed: ReadonlySet<string>;
  extras: PublishedPlannerExtras;
};

/** Prepare a durable snapshot just before publication, using freshly loaded
 * authorized state. This is a UX/data-loss guard, NOT authoritative validation;
 * the server publisher remains disabled until server checks are complete. */
export function createPlannerPublicationPreflight(loadFresh: (context: PlannerDraftContext) => Promise<FreshPlannerState>) {
  return async (context: PlannerDraftContext, snapshot: PlannerEditorSnapshot, basePlanUpdatedAt: string | null) => {
    const fresh = await loadFresh(context);
    // Server truth wins for ticked boxes: put back any the draft removed or changed.
    if (fresh.plan) snapshot = reinstateCompletedBlocks(snapshot, plannerGridFromPlan(fresh.plan, fresh.completed, fresh.extras, fresh.today));
    const restored = restorePlannerDraft({snapshot,context,today:fresh.today,freshPlan:fresh.plan,freshPlanUpdatedAt:fresh.planUpdatedAt,basePlanUpdatedAt,completed:fresh.completed,publishedExtras:fresh.extras});
    if (!restored.canPublish) return {snapshot,blocked:true,message:"برنامه یا وضعیت فعالیت‌ها تغییر کرده است. پیش‌نویس حفظ شد؛ تغییرات را بررسی کن."};
    return {
      blocked:false,
      snapshot:plannerSnapshotFromEditor({title:restored.title,notes:restored.notes,weekStart:context.weekStart,today:fresh.today,planStatus:fresh.plan?.status??null,grid:restored.grid,routines:restored.routines,weekExtra:restored.weekExtra}),
    };
  };
}

/** Ticked boxes of the published plan always come back exactly as published,
 * on their own day and position. Nothing else in the draft changes. */
export function reinstateCompletedBlocks(snapshot: PlannerEditorSnapshot, live: PlannerEditorGrid): PlannerEditorSnapshot {
  const completed = live.flatMap((day, dayIndex) => day.map((block, index) => ({block, dayIndex, index})))
    .filter(entry => entry.block?.completed && entry.block.sourceItemId);
  if (!completed.length) return snapshot;
  const ids = new Set(completed.map(entry => entry.block!.sourceItemId));
  const grid = (structuredClone(snapshot.editor.grid) as PlannerEditorGrid)
    .map(day => day.filter(block => !(block && ids.has(block.sourceItemId))));
  for (const {block, dayIndex, index} of completed) grid[dayIndex].splice(Math.min(index, grid[dayIndex].length), 0, structuredClone(block!));
  return {...snapshot, editor: {...snapshot.editor, grid}};
}
