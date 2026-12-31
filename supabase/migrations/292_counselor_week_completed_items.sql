-- Ticked boxes of one student's week for the plan editor (2026-12-31).
-- counselor_completed_plan_item_ids() only returns today's ticks, while the
-- editor may change the last 28 days, so yesterday's ticked boxes looked
-- editable and publishing failed. Read-only.
create or replace function public.counselor_week_completed_item_ids(target_student_id uuid, target_week_start date)
returns table(item_id uuid)
language plpgsql
stable security definer
set search_path to ''
as $function$
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
     or not exists(select 1 from public.counselor_students a where a.student_id=target_student_id and a.counselor_id=(select auth.uid()))
  then raise exception 'Only counselors can view completion flags' using errcode='42501'; end if;
  return query
  select c.item_id
  from public.weekly_plans p
  join public.weekly_plan_items i on i.plan_id=p.id
  join public.weekly_plan_item_completions c on c.item_id=i.id
  where p.counselor_id=(select auth.uid()) and p.student_id=target_student_id
    and p.week_start=target_week_start and p.status='published'::public.content_status;
end; $function$;
revoke all on function public.counselor_week_completed_item_ids(uuid,date) from public, anon;
grant execute on function public.counselor_week_completed_item_ids(uuid,date) to authenticated;
