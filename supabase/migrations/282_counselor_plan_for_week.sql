-- 282: Load only the one plan the editor opens (student + week) instead of every plan of the counselor.
-- Used by lib/planner-fresh-state.ts when a draft opens and right before publication. Same shape as
-- counselor_plan_editor_page (invoker, RLS applies). Rollback: supabase/rollbacks/282_counselor_plan_for_week.rollback.sql
create or replace function public.counselor_plan_for_week(target_student_id uuid, target_week_start date)
returns jsonb language plpgsql stable set search_path to '' as $function$
declare me uuid := (select auth.uid()); result jsonb;
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role then
    raise exception 'Counselor only' using errcode = '42501';
  end if;
  if target_student_id is null or target_week_start is null then raise exception 'Invalid plan context' using errcode = '22023'; end if;
  select jsonb_build_object('counselor_id',me,'plans',coalesce((select jsonb_agg(jsonb_build_object(
    'id',p.id,'student_id',p.student_id,'week_start',p.week_start,'title',p.title,'notes',p.notes,
    'status',p.status,'updated_at',p.updated_at,'routines',p.routines,
    'weekly_plan_items',coalesce((select jsonb_agg(jsonb_build_object(
      'id',i.id,'day_of_week',i.day_of_week,'duration_minutes',i.duration_minutes,
      'subject',i.subject,'chapter',i.chapter,'activity_type',i.activity_type,
      'target_test_count',i.target_test_count,'details',i.details,'sort_order',i.sort_order,
      'source_grade',i.source_grade,'preparation_track',i.preparation_track,
      'recommended_publisher',i.recommended_publisher,'exam_year',i.exam_year,'linked_exam_id',i.linked_exam_id
    )) from public.weekly_plan_items i where i.plan_id=p.id),'[]'::jsonb)
  ) order by p.id) from public.weekly_plans p
    where p.counselor_id=me and p.student_id=target_student_id and p.week_start=target_week_start),'[]'::jsonb)) into result;
  return result;
end; $function$;
revoke all on function public.counselor_plan_for_week(uuid, date) from public, anon;
grant execute on function public.counselor_plan_for_week(uuid, date) to authenticated;
notify pgrst, 'reload schema';
