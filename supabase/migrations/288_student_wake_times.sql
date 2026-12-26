-- 288: daily wake time (owner 2026-12-26).
-- The student records today's wake time once a day (analog clock card in
-- «برنامهٔ امروز من»); the assigned counselor sees the last 7 Tehran days.
create table if not exists private.student_wake_times (
  student_id uuid not null references public.profiles(id) on delete cascade,
  wake_day date not null,
  wake_minutes smallint not null check (wake_minutes between 0 and 1439),
  updated_at timestamptz not null default now(),
  primary key (student_id, wake_day)
);
alter table private.student_wake_times enable row level security;
revoke all on private.student_wake_times from public, anon, authenticated;

create or replace function public.student_wake_time_state()
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare me uuid := private.require_active_student(); today date := timezone('Asia/Tehran', now())::date;
begin
  return pg_catalog.jsonb_build_object('today', today,
    'today_minutes', (select w.wake_minutes from private.student_wake_times w where w.student_id=me and w.wake_day=today),
    'last_minutes', (select w.wake_minutes from private.student_wake_times w where w.student_id=me order by w.wake_day desc limit 1));
end;
$function$;
revoke all on function public.student_wake_time_state() from public, anon;
grant execute on function public.student_wake_time_state() to authenticated;

create or replace function public.student_set_wake_time(target_minutes integer)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare me uuid := private.require_active_student(); today date := timezone('Asia/Tehran', now())::date;
begin
  if target_minutes is null or target_minutes < 0 or target_minutes > 1439 then raise exception 'Invalid wake time' using errcode='22023'; end if;
  insert into private.student_wake_times(student_id, wake_day, wake_minutes) values (me, today, target_minutes)
  on conflict (student_id, wake_day) do update set wake_minutes=excluded.wake_minutes, updated_at=now();
  return pg_catalog.jsonb_build_object('today', today, 'today_minutes', target_minutes, 'last_minutes', target_minutes);
end;
$function$;
revoke all on function public.student_set_wake_time(integer) from public, anon;
grant execute on function public.student_set_wake_time(integer) to authenticated;

create or replace function public.counselor_student_wake_times(target_student_id uuid)
returns table(wake_day date, wake_minutes integer)
language plpgsql
stable security definer
set search_path to ''
as $function$
declare today date := timezone('Asia/Tehran', now())::date;
begin
  if not private.counselor_currently_assigned(target_student_id) then raise exception 'Student not available' using errcode='42501'; end if;
  return query select w.wake_day, w.wake_minutes::integer from private.student_wake_times w
   where w.student_id=target_student_id and w.wake_day between today-6 and today order by w.wake_day desc;
end;
$function$;
revoke all on function public.counselor_student_wake_times(uuid) from public, anon;
grant execute on function public.counselor_student_wake_times(uuid) to authenticated;
