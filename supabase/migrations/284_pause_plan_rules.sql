-- 284: pause the grade 12 «تجربی» plan rules (owner, 2026-12-25 21:06). Publication no longer calls
-- private.planner_validate_plan_rules; the function is kept so the rules can be turned back on.
-- Rollback: supabase/rollbacks/284_pause_plan_rules.rollback.sql (re-adds the call).
CREATE OR REPLACE FUNCTION public.planner_publish_working_draft(target_student_id uuid, target_week_start date, expected_revision text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d private.planner_working_drafts%rowtype;
begin
 perform private.require_planner_draft_access(target_student_id);
 if target_week_start is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then raise exception 'Invalid draft' using errcode='22023'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text || ':' || target_student_id::text || ':' || target_week_start::text,73418));
 select * into d from private.planner_working_drafts where counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update;
 if not found or d.revision::text<>expected_revision then raise exception 'Draft has changed' using errcode='40001'; end if;
 if d.plan_id is not null then perform 1 from public.weekly_plans where id=d.plan_id and counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update; end if;
 if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)) then raise exception 'Student plan is busy; retry publication' using errcode='40001'; end if;
 perform 1 from public.counselor_students where counselor_id=(select auth.uid()) and student_id=target_student_id for update;
 if not found then raise exception 'Student not available' using errcode='42501'; end if;
 perform private.require_planner_draft_access(target_student_id);
 perform private.planner_validate_publication(target_student_id,d.plan_id,target_week_start,d.snapshot);
 return private.planner_publish_working_draft_unvalidated(target_student_id,target_week_start,expected_revision);
end; $function$;
notify pgrst, 'reload schema';
