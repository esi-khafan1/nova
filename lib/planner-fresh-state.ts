import type { SupabaseClient } from "@supabase/supabase-js";
import { tehranToday } from "./student-planning";
import type { CounselorWeeklyPlan } from "../components/dashboard/weekly-plan-builder";
import type { PlannerDraftContext } from "./planner-draft-session";
import type { FreshPlannerState } from "./planner-publication-preflight";

const record = (x:unknown): x is Record<string,unknown> => Boolean(x && typeof x === "object" && !Array.isArray(x));
/** Reload before restore and publication. All reads run under the caller's
 * session and fail closed on missing data or changed counselor/plan identity. */
export async function loadFreshPlannerState(client:SupabaseClient, context:PlannerDraftContext, counselorId:string):Promise<FreshPlannerState> {
 const [auth, loaded, completed] = await Promise.all([
  // Only this student's plan for this week (migration 282); loading every plan of the counselor made opening slow.
  client.auth.getUser(), client.rpc('counselor_plan_for_week',{target_student_id:context.studentId,target_week_start:context.weekStart}), // Ticks of this student's week (migration 292); the old RPC only returned today's ticks.
  client.rpc('counselor_week_completed_item_ids',{target_student_id:context.studentId,target_week_start:context.weekStart}),
 ]);
 const page=loaded.data as {counselor_id?:unknown;plans?:unknown}|null;
 if(loaded.error || !record(page) || typeof page.counselor_id!=='string' || !Array.isArray(page.plans)) throw new Error('Planner data unavailable');
 if(auth.error || !auth.data.user || auth.data.user.id!==counselorId || page.counselor_id!==counselorId || completed.error || !Array.isArray(completed.data) || completed.data.some((x:unknown)=>!record(x)||typeof x.item_id!=='string')) throw new Error('Planner data unavailable');
 const matches=(page.plans as CounselorWeeklyPlan[]).filter(p=>p.student_id===context.studentId && p.week_start===context.weekStart);
 if(matches.length>1 || (matches[0]?.id??null)!==context.planId)throw new Error('Plan context changed');
 const plan=matches[0]??null;
 if(plan && (typeof plan.updated_at!=='string' || !Number.isFinite(Date.parse(plan.updated_at))))throw new Error('Plan version unavailable');
 let extras:{week:Record<string,unknown>;items:Record<string,Record<string,unknown>>}={week:{},items:{}};
 if(plan?.status==='published'){
  const result=await client.rpc('planner_get_published_extras',{target_plan_id:plan.id});
  if(result.error||!record(result.data)||!record(result.data.week)||!record(result.data.items)||Object.values(result.data.items).some(value=>!record(value)))throw new Error('Plan metadata unavailable');
  extras={week:result.data.week,items:result.data.items as Record<string,Record<string,unknown>>};
 }
 return {today:tehranToday(),plan,planUpdatedAt:plan?.updated_at??null,completed:new Set(completed.data.map((row:{item_id:string})=>row.item_id)),extras};
}
