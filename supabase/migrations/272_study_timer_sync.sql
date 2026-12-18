-- 272: offline-first study timer (owner, 2026-12-18).
--
-- The timer runs in the student's browser and keeps working without a
-- connection. Every action (start, pause, presence pause, resume, stop) is
-- queued on the device with the time it happened and sent later in order via
-- study_timer_sync. The browser never sends video or anything else: only these
-- timer events.
--
-- Times come from the device, so the server never trusts them blindly: each
-- event time is clamped to [the session's last change, now()] and to at most
-- 12 hours ago. Changing the phone clock cannot move time into the future or
-- before an earlier event. Replays are harmless: a start with an existing id,
-- a pause of a paused session, a resume of a running one or a stop of a closed
-- one is skipped. The auto-stop rules are kept (planned + 30 min overtime;
-- a pause over 20 minutes closes the session at the pause start).
-- The old per-action functions stay for pages still open on the old code.

create or replace function private.study_timer_clamp(s private.study_sessions, at_time timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select greatest(
    s.started_at, coalesce(s.resumed_at, s.started_at), coalesce(s.paused_at, s.started_at),
    now() - interval '12 hours',
    least(now(), coalesce(at_time, now())));
$$;

create or replace function public.study_timer_sync(events jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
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
          and plan.week_start + item.day_of_week = day;
        if item_subject is null then
          raise exception 'Only own published boxes of today can be timed' using errcode = '42501';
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
end; $$;

revoke all on function private.study_timer_clamp(private.study_sessions, timestamptz) from public, anon, authenticated;
revoke all on function public.study_timer_sync(jsonb) from public, anon;
grant execute on function public.study_timer_sync(jsonb) to authenticated;
