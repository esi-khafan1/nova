-- 274: time boxes from other days (owner + Yas, 2026-12-21).
--
-- Students may run the focus timer (and presence camera) on their own
-- published boxes from 7 days back to 7 days ahead, not only today's. The
-- session's study_day stays the day the timer actually ran.
-- A box of a coming day (up to 7 days ahead) can be ticked done early only
-- when the student has already timed it; past boxes work as before.
-- Bodies are the live definitions with only these conditions changed.

CREATE OR REPLACE FUNCTION public.study_timer_start(target_item_id uuid, target_label text, target_planned_minutes integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := private.require_active_student();
  today date := timezone('Asia/Tehran', now())::date;
  clean_label text := btrim(coalesce(target_label, ''));
  item_subject text;
  created private.study_sessions%rowtype;
begin
  if target_planned_minutes is null or target_planned_minutes not between 5 and 720 then
    raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));
  if target_item_id is not null then
    select item.subject into item_subject
    from public.weekly_plan_items item
    join public.weekly_plans plan on plan.id = item.plan_id
    where item.id = target_item_id and plan.student_id = me and plan.status = 'published'
      and plan.week_start + item.day_of_week between today - 7 and today + 7;
    if item_subject is null then
      raise exception 'Only own published boxes from 7 days back to 7 days ahead can be timed' using errcode = '42501';
    end if;
    if clean_label = '' then clean_label := item_subject; end if;
  end if;
  if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
    raise exception 'Invalid timer label' using errcode = '22023';
  end if;
  perform private.study_timer_close_stale(me);
  if exists (select 1 from private.study_sessions where student_id = me and ended_at is null) then
    raise exception 'Another timer is already running' using errcode = '55006';
  end if;
  insert into private.study_sessions (student_id, item_id, label, study_day, planned_minutes)
  values (me, target_item_id, clean_label, today, target_planned_minutes::smallint)
  returning * into created;
  return private.study_session_json(created);
end; $function$;

CREATE OR REPLACE FUNCTION public.study_timer_sync(events jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := private.require_active_student();
  e jsonb;
  kind text;
  sid uuid;
  at_time timestamptz;
  s private.study_sessions%rowtype;
  other private.study_sessions%rowtype;
  item_subject text;
  clean_label text;
  planned integer;
  day date;
  cap timestamptz;
begin
  if events is null or jsonb_typeof(events) <> 'array' or jsonb_array_length(events) > 100 then
    raise exception 'events must be an array of at most 100 items' using errcode = '22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(me::text, 73041));

  for e in select value from jsonb_array_elements(events) loop
    kind := e->>'kind';
    begin
      sid := (e->>'session_id')::uuid;
      at_time := (e->>'at')::timestamptz;
    exception when others then
      raise exception 'Invalid timer event' using errcode = '22023';
    end;
    if sid is null or kind is null then raise exception 'Invalid timer event' using errcode = '22023'; end if;
    at_time := least(now(), greatest(now() - interval '12 hours', coalesce(at_time, now())));

    if kind = 'start' then
      if exists (select 1 from private.study_sessions where id = sid) then
        if not exists (select 1 from private.study_sessions where id = sid and student_id = me) then
          raise exception 'Timer not found' using errcode = '42501';
        end if;
        continue; -- replayed start
      end if;
      planned := nullif(e->>'planned_minutes', '')::integer;
      if planned is null or planned not between 5 and 720 then
        raise exception 'Planned minutes must be between 5 and 720' using errcode = '22023';
      end if;
      clean_label := btrim(coalesce(e->>'label', ''));
      day := timezone('Asia/Tehran', at_time)::date;
      if nullif(e->>'item_id', '') is not null then
        select item.subject into item_subject
        from public.weekly_plan_items item
        join public.weekly_plans plan on plan.id = item.plan_id
        where item.id = (e->>'item_id')::uuid and plan.student_id = me and plan.status = 'published'
          and plan.week_start + item.day_of_week between day - 7 and day + 7;
        if item_subject is null then
          raise exception 'Only own published boxes from 7 days back to 7 days ahead can be timed' using errcode = '42501';
        end if;
        if clean_label = '' then clean_label := item_subject; end if;
      end if;
      if char_length(clean_label) not between 1 and 160 or clean_label ~ '[[:cntrl:]]' then
        raise exception 'Invalid timer label' using errcode = '22023';
      end if;
      -- One timer at a time: an older open timer (another device) ends where this one starts.
      select * into other from private.study_sessions where student_id = me and ended_at is null for update;
      if other.id is not null then
        update private.study_sessions
        set ended_at = coalesce(paused_at, greatest(started_at, coalesce(resumed_at, started_at), at_time)),
            paused_at = null, paused_by = null, end_reason = 'student'
        where id = other.id;
      end if;
      insert into private.study_sessions (id, student_id, item_id, label, study_day, planned_minutes, started_at)
      values (sid, me, nullif(e->>'item_id', '')::uuid, clean_label, day, planned::smallint, at_time);
      continue;
    end if;

    select * into s from private.study_sessions where id = sid and student_id = me for update;
    if s.id is null then raise exception 'Timer not found' using errcode = '42501'; end if;
    if s.ended_at is not null then continue; end if; -- already closed (replay or auto-stop)
    at_time := private.study_timer_clamp(s, at_time);
    cap := s.started_at + make_interval(mins => s.planned_minutes + 30, secs => s.paused_seconds);

    if kind in ('pause', 'presence_pause') then
      if s.paused_at is not null then continue; end if;
      if at_time > cap then
        update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
      else
        update private.study_sessions
        set paused_at = at_time, paused_by = case when kind = 'pause' then 'student' else 'presence' end
        where id = s.id;
      end if;
    elsif kind = 'resume' then
      if s.paused_at is null then continue; end if;
      if at_time - s.paused_at > interval '20 minutes' then
        update private.study_sessions
        set ended_at = s.paused_at, paused_at = null, paused_by = null, end_reason = 'auto_pause'
        where id = s.id;
      else
        update private.study_sessions
        set paused_seconds = paused_seconds + greatest(0, floor(extract(epoch from (at_time - paused_at)))::integer),
            paused_at = null, paused_by = null, resumed_at = at_time
        where id = s.id;
      end if;
    elsif kind = 'stop' then
      if s.paused_at is not null then
        update private.study_sessions
        set ended_at = s.paused_at, paused_at = null, paused_by = null,
            end_reason = case when at_time - s.paused_at > interval '20 minutes' then 'auto_pause' else 'student' end
        where id = s.id;
      elsif at_time > cap then
        update private.study_sessions set ended_at = cap, end_reason = 'auto_overtime' where id = s.id;
      else
        update private.study_sessions set ended_at = at_time, end_reason = 'student' where id = s.id;
      end if;
    else
      raise exception 'Invalid timer event' using errcode = '22023';
    end if;
  end loop;

  return public.study_timer_today();
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress(target_item_id uuid, target_completed boolean, target_completed_test_count integer, target_completed_minutes integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
  target_activity public.study_activity_type;
  tehran_today date := timezone('Asia/Tehran', now())::date;
begin
  if target_completed is null then raise exception 'Completion state is required'; end if;
  if (select private.current_user_role()) is distinct from 'student'::public.app_role then
    raise exception 'Only students can update plan progress';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));

  select plan.student_id, item.activity_type into target_student_id, target_activity
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published'
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.registration_status='active')
    and (plan.week_start + item.day_of_week <= tehran_today
         or (plan.week_start + item.day_of_week <= tehran_today + 7
             and exists(select 1 from private.study_sessions s
                        where s.item_id = item.id and s.student_id = (select auth.uid()))));
  if target_student_id is null then
    raise exception 'Only own published activities through today can be updated';
  end if;

  if not target_completed and (target_completed_test_count is not null or target_completed_minutes is not null) then
    raise exception 'Clear values when removing progress';
  end if;
  if target_activity = 'practice_tests'::public.study_activity_type then
    if target_completed_minutes is not null then raise exception 'Test boxes accept only a test count'; end if;
    if target_completed_test_count is not null and target_completed_test_count not between 1 and 5000 then
      raise exception 'Test count must be between 1 and 5000';
    end if;
  else
    if target_completed_test_count is not null then raise exception 'Test count is only supported for test activities'; end if;
    if target_completed_minutes is not null and target_completed_minutes not between 1 and 1440 then
      raise exception 'Study minutes must be between 1 and 1440';
    end if;
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions
      (item_id,student_id,completed_at,checked_at,completed_test_count,completed_minutes)
    values (target_item_id,target_student_id,now(),now(),target_completed_test_count::smallint,target_completed_minutes::smallint)
    on conflict (item_id) do update set
      completed_at = excluded.completed_at,
      completed_test_count = excluded.completed_test_count,
      completed_minutes = case when target_activity = 'practice_tests'::public.study_activity_type and weekly_plan_item_completions.test_duration_recorded then weekly_plan_item_completions.completed_minutes else excluded.completed_minutes end;
      -- checked_at deliberately retains the first tick time on edits.
  else
    delete from public.weekly_plan_item_completions
    where item_id=target_item_id and student_id=target_student_id;
  end if;
end; $function$;

CREATE OR REPLACE FUNCTION public.set_weekly_plan_item_progress(target_item_id uuid, target_completed boolean, target_completed_test_count integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  target_student_id uuid;
  target_activity public.study_activity_type;
  target_test_goal smallint;
  tehran_today date := timezone('Asia/Tehran', now())::date;
begin
  if (select private.current_user_role())
    is distinct from 'student'::public.app_role
  then
    raise exception 'Only students can update plan progress';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text,73033));

  select plan.student_id, item.activity_type, item.target_test_count
  into target_student_id, target_activity, target_test_goal
  from public.weekly_plan_items item
  join public.weekly_plans plan on plan.id = item.plan_id
  where item.id = target_item_id
    and plan.student_id = (select auth.uid())
    and plan.status = 'published'
    and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.registration_status='active')
    and (plan.week_start + item.day_of_week <= tehran_today
         or (plan.week_start + item.day_of_week <= tehran_today + 7
             and exists(select 1 from private.study_sessions s
                        where s.item_id = item.id and s.student_id = (select auth.uid()))));

  if target_student_id is null then
    raise exception 'Only own published activities through today can be updated';
  end if;

  if target_activity = 'practice_tests'::public.study_activity_type
    and target_completed
    and (
      target_test_goal is null
      or target_completed_test_count is null
      or target_completed_test_count not between 1 and 5000
    )
  then
    raise exception 'Completed test count is required';
  end if;

  if target_activity <> 'practice_tests'::public.study_activity_type
    and target_completed_test_count is not null
  then
    raise exception 'Test count is only supported for test activities';
  end if;

  if target_completed then
    insert into public.weekly_plan_item_completions (
      item_id,
      student_id,
      completed_at,
      checked_at,
      completed_test_count
    )
    values (
      target_item_id,
      target_student_id,
      now(),
      now(),
      case
        when target_activity = 'practice_tests'::public.study_activity_type
          then target_completed_test_count::smallint
        else null
      end
    )
    on conflict (item_id) do update set
      completed_at = excluded.completed_at,
      completed_test_count = excluded.completed_test_count;
      -- checked_at is deliberately not updated: the first tick stays auditable.
  else
    delete from public.weekly_plan_item_completions
    where item_id = target_item_id
      and student_id = target_student_id;
  end if;
end;
$function$;
