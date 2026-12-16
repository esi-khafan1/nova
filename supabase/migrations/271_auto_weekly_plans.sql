-- 271: automatic weekly plans for owner test students.
-- A listed student always has a published plan covering the next 7 days
-- (Tehran time), with at least 4 boxes on every day. Checked daily by pg_cron;
-- a new 7-day plan is created only when the current one is about to end.
create extension if not exists pg_cron with schema pg_catalog;

create table if not exists private.auto_plan_students (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  counselor_id uuid not null references public.profiles(id) on delete restrict,
  note text,
  created_at timestamptz not null default now()
);
alter table private.auto_plan_students enable row level security;
revoke all on private.auto_plan_students from public, anon, authenticated;

create or replace function private.auto_weekly_plans_run()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  s record;
  today date := (now() at time zone 'Asia/Tehran')::date;
  covered date;
  start_day date;
  new_plan uuid;
  made integer := 0;
  d integer;
  b integer;
  subj text[] := array['ریاضی ۱','فیزیک ۱','شیمی ۱','هندسه ۱','ادبیات فارسی ۱','عربی ۱','زبان انگلیسی ۱'];
  acts public.study_activity_type[] := array['lesson','practice_tests','review','homework']::public.study_activity_type[];
  mins smallint[] := array[90,60,60,45]::smallint[];
begin
  for s in select * from private.auto_plan_students loop
    select max(p.week_start + coalesce((select max(i.day_of_week) from public.weekly_plan_items i where i.plan_id = p.id), 6))
      into covered
      from public.weekly_plans p
     where p.student_id = s.student_id and p.status in ('draft','published');
    if covered is not null and covered >= today + 1 then continue; end if;
    start_day := greatest(today, coalesce(covered + 1, today));
    if exists (select 1 from public.weekly_plans p where p.student_id = s.student_id and p.week_start = start_day) then continue; end if;

    insert into public.weekly_plans(counselor_id, student_id, week_start, title, status)
    values (s.counselor_id, s.student_id, start_day, 'برنامه هفتگی', 'published')
    returning id into new_plan;

    for d in 0..6 loop
      for b in 1..4 loop
        insert into public.weekly_plan_items(plan_id, day_of_week, duration_minutes, subject, activity_type, sort_order)
        values (new_plan, d, mins[b], subj[1 + ((d + b - 1) % array_length(subj, 1))], acts[b], b - 1);
      end loop;
    end loop;
    made := made + 1;
  end loop;
  return made;
end; $$;
revoke all on function private.auto_weekly_plans_run() from public, anon, authenticated;

-- 00:05 Tehran = 20:35 UTC (Iran has no DST).
select cron.unschedule(jobid) from cron.job where jobname = 'nova-auto-weekly-plans';
select cron.schedule('nova-auto-weekly-plans', '35 20 * * *', 'select private.auto_weekly_plans_run()');
