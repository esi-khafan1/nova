-- Rollback 291: restore the three functions; keep the column/table (no data loss).
CREATE OR REPLACE FUNCTION private.planner_publish_working_draft_unvalidated(target_student_id uuid, target_week_start date, expected_revision text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := (select auth.uid());
  draft private.planner_working_drafts%rowtype;
  current_updated_at timestamptz;
  saved_id uuid;
  review_transfer jsonb;
begin
  perform private.require_planner_draft_access(target_student_id);
  if target_week_start is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then
    raise exception 'Invalid draft' using errcode='22023';
  end if;
  -- The legacy v8/v9 path locks an existing plan row before the student lock.
  -- Keep that order, and acquire the assignment row after the student lock as
  -- the study-update path does, to avoid a lock-order cycle.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text || ':' || target_student_id::text || ':' || target_week_start::text, 73418));
  select * into draft from private.planner_working_drafts d
  where d.counselor_id=me and d.student_id=target_student_id and d.week_start=target_week_start for update;
  if not found or draft.revision::text <> expected_revision then
    raise exception 'Draft has changed' using errcode='40001';
  end if;
  if draft.plan_id is not null then
    select p.updated_at into current_updated_at from public.weekly_plans p
    where p.id=draft.plan_id and p.counselor_id=me and p.student_id=target_student_id and p.week_start=target_week_start for update;
    if not found or current_updated_at is distinct from draft.base_plan_updated_at then
      raise exception 'Published plan has changed' using errcode='40001';
    end if;
  end if;
  -- Older save endpoints take the student lock before the plan row, whereas
  -- v8/v9 take the plan row first. Never wait while holding a plan row: if an
  -- older writer holds this lock, abort safely instead of forming a deadlock.
  if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text, 73033)) then
    raise exception 'Student plan is busy; retry publication' using errcode='40001';
  end if;
  perform 1 from public.counselor_students where counselor_id=me and student_id=target_student_id for update;
  if not found then raise exception 'Student not available' using errcode='42501'; end if;
  perform private.require_planner_draft_access(target_student_id);
  if draft.plan_id is null and exists (select 1 from public.weekly_plans p where p.counselor_id=me and p.student_id=target_student_id and p.week_start=target_week_start) then
    raise exception 'Plan has changed' using errcode='40001';
  end if;

  -- Drafts may be incomplete while editing. Reject malformed snapshots instead
  -- of silently dropping any data, and let v9 validate the complete plan.
  if jsonb_typeof(draft.snapshot->'title') is distinct from 'string'
     or jsonb_typeof(draft.snapshot->'notes') is distinct from 'string'
     or jsonb_typeof(draft.snapshot->'items') is distinct from 'array'
     or jsonb_typeof(draft.snapshot->'routines') is distinct from 'array' then
    raise exception 'Draft is incomplete' using errcode='22023';
  end if;
  review_transfer := private.planner_stage_review_transfer(draft.plan_id,draft.snapshot->'items',draft.snapshot->'extras');
  saved_id := public.save_weekly_plan_v9(
    draft.plan_id, target_student_id, target_week_start,
    draft.snapshot->>'title', draft.snapshot->>'notes', 'published'::public.content_status,
    draft.snapshot->'items', draft.snapshot->'routines'
  );
  -- Optional rich metadata is installed in migration 122. Store it in the same
  -- transaction as the legacy plan; any mapping/validation failure rolls both back.
  if draft.snapshot ? 'extras' then
    perform private.planner_persist_published_extras(saved_id,draft.snapshot->'items',draft.snapshot->'extras');
  end if;
  perform private.planner_restore_review_transfer(saved_id,review_transfer);
  delete from private.planner_working_drafts d where d.counselor_id=me and d.student_id=target_student_id
    and d.week_start=target_week_start and d.revision::text=expected_revision;
  if not found then raise exception 'Draft has changed' using errcode='40001'; end if;
  return saved_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.designer_exam_boxes()
 RETURNS TABLE(item_id uuid, plan_id uuid, student_id uuid, student_name text, box_date date, day_of_week smallint, week_start date, subject text, chapter text, duration_minutes smallint, linked_exam_id uuid, linked_exam_title text, linked_exam_owned boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'exam_designer'::public.app_role then
   raise exception 'Only exam designers can view exam boxes' using errcode='42501';
 end if;
 return query
 select i.id, p.id, p.student_id, coalesce(nullif(btrim(pr.full_name),''),'دانشآموز نووا'),
   (p.week_start + i.day_of_week)::date, i.day_of_week, p.week_start,
   i.subject, i.chapter, i.duration_minutes,
   i.linked_exam_id, e.title, coalesce(e.counselor_id=(select auth.uid()),false)
 from public.weekly_plan_items i
 join public.weekly_plans p on p.id=i.plan_id
 join public.profiles pr on pr.id=p.student_id
 left join public.exams e on e.id=i.linked_exam_id
 where p.status='published'
   and i.activity_type::text='exam'
   and pr.role='student'
   and pr.registration_status='active'
   and ((p.week_start + i.day_of_week) >= timezone('Asia/Tehran',now())::date or i.linked_exam_id is not null)
 order by (p.week_start + i.day_of_week), pr.full_name, i.sort_order, i.id
 limit 500;
end $function$;

CREATE OR REPLACE FUNCTION public.student_dashboard_page(page_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); active boolean; result jsonb;
begin
 if (select private.current_user_role()) is distinct from 'student'::public.app_role then raise exception 'Student only' using errcode='42501'; end if;
 if page_offset is null or page_offset<0 then raise exception 'Invalid offset'; end if;
 select p.registration_status='active' into active from public.profiles p where p.id=me;
 if not coalesce(active,false) then
  return jsonb_build_object('student_id',me,'active',false,'plans','[]'::jsonb,'completions','[]'::jsonb,'has_more',false);
 end if;
 with selected as materialized (
  select p.id,p.title,p.week_start,p.notes,p.routines from public.weekly_plans p
  where p.student_id=me and p.status='published'
  order by p.week_start desc,p.id limit 201 offset page_offset
 ), page as materialized (
  select * from selected order by week_start desc,id limit 200
 )
 select jsonb_build_object(
  'student_id',me,'active',true,
  'plans',coalesce((select jsonb_agg(jsonb_build_object(
   'id',p.id,'title',p.title,'week_start',p.week_start,'notes',p.notes,'routines',p.routines,
   'weekly_plan_items',coalesce((select jsonb_agg(jsonb_build_object(
    'id',i.id,'plan_id',i.plan_id,'day_of_week',i.day_of_week,'duration_minutes',i.duration_minutes,
    'subject',i.subject,'chapter',i.chapter,'activity_type',i.activity_type,'target_test_count',i.target_test_count,
    'details',i.details,'recommended_publisher',i.recommended_publisher,'sort_order',i.sort_order,'source_grade',i.source_grade,
    'preparation_track',i.preparation_track,'exam_year',i.exam_year,
    'linked_exam_id',(select e.id from public.exams e where e.id=i.linked_exam_id and e.status='published' limit 1)
   ) order by i.sort_order,i.id) from public.weekly_plan_items i where i.plan_id=p.id),'[]'::jsonb)
  ) order by p.week_start desc,p.id) from page p),'[]'::jsonb),
  'completions',coalesce((select jsonb_agg(jsonb_build_object(
   'item_id',c.item_id,'completed_at',c.completed_at,'completed_test_count',c.completed_test_count,'completed_minutes',c.completed_minutes,'test_duration_recorded',c.test_duration_recorded
  ) order by c.item_id) from public.weekly_plan_item_completions c
  where c.student_id=me and exists(select 1 from public.weekly_plan_items i join page p on p.id=i.plan_id where i.id=c.item_id)),'[]'::jsonb),
  'has_more',(select count(*)>200 from selected)
 ) into result;
 return result;
end; $function$;

drop function if exists private.planner_apply_exam_extensions(uuid);
