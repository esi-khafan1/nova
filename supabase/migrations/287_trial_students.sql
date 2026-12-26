-- 287: trial students for new counselors (owner 2026-12-26).
-- Every approved counselor who has never had a student gets two made-up
-- grade 12 students (mathematics + experimental_sciences) to plan for.
-- When the counselor's first real student is assigned, the made-up students
-- are hidden (disabled, never deleted). Admin sees their plans on
-- /dashboard/admin/trial-plans. They are left out of admin lists, counts,
-- the renewal review, sheet export and renewal state.

create table if not exists private.trial_students (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  counselor_id uuid not null references public.profiles(id) on delete cascade,
  study_field public.study_field not null,
  created_at timestamptz not null default now(),
  hidden_at timestamptz
);
create index if not exists trial_students_counselor_idx on private.trial_students(counselor_id);
alter table private.trial_students enable row level security;
revoke all on private.trial_students from public, anon, authenticated;

create or replace function private.create_trial_students(target_counselor uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  math_names text[] := array['علیرضا کریمی','محمد حسین‌زاده','امیرحسین نوری','پارسا عباسی','سینا رضایی','مهدی صادقی','آرمین قاسمی','حسین مرادی'];
  bio_names text[] := array['فاطمه رحیمی','زهرا موسوی‌نیا','نگار احمدی','مریم کاظمی','سارا جعفری','هستی فرهادی','ریحانه اکبری','نازنین صالحی'];
  slot integer;
  field public.study_field;
  new_id uuid;
  student_name text;
begin
  if not exists(select 1 from public.counselor_profiles c where c.user_id=target_counselor and c.approval_status='approved') then return; end if;
  if exists(select 1 from private.trial_students t where t.counselor_id=target_counselor) then return; end if;
  if exists(select 1 from public.counselor_students cs where cs.counselor_id=target_counselor) then return; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('trial_students', 0));
  select (count(*)/2)::integer into slot from private.trial_students;
  foreach field in array array['mathematics','experimental_sciences']::public.study_field[] loop
    new_id := gen_random_uuid();
    student_name := case when field='mathematics' then math_names[1 + slot % 8] else bio_names[1 + slot % 8] end;
    insert into auth.users(id, instance_id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    values (new_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      'trial-' || pg_catalog.replace(new_id::text, '-', '') || '@trial.nova-academy.invalid',
      '{"provider":"email","providers":["email"]}'::jsonb,
      pg_catalog.jsonb_build_object('full_name', student_name, 'nova_trial', true), now(), now());
    update public.profiles set full_name=student_name, grade=12, study_field=field, registration_status='active' where id=new_id;
    insert into private.trial_students(student_id, counselor_id, study_field) values (new_id, target_counselor, field);
    insert into public.counselor_students(counselor_id, student_id) values (target_counselor, new_id);
  end loop;
end;
$function$;
revoke all on function private.create_trial_students(uuid) from public, anon, authenticated;

create or replace function private.trial_students_on_counselor_approved()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.approval_status='approved' then perform private.create_trial_students(new.user_id); end if;
  return new;
end;
$function$;
revoke all on function private.trial_students_on_counselor_approved() from public, anon, authenticated;

drop trigger if exists trial_students_on_counselor_approved on public.counselor_profiles;
create trigger trial_students_on_counselor_approved
after insert or update of approval_status on public.counselor_profiles
for each row execute function private.trial_students_on_counselor_approved();

create or replace function private.hide_trial_students_on_real_assignment()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if exists(select 1 from private.trial_students t where t.student_id=new.student_id) then return new; end if;
  if not exists(select 1 from private.trial_students t where t.counselor_id=new.counselor_id and t.hidden_at is null) then return new; end if;
  update public.profiles p set registration_status='disabled'
   where p.id in (select t.student_id from private.trial_students t where t.counselor_id=new.counselor_id and t.hidden_at is null)
     and p.registration_status<>'disabled';
  update private.trial_students t set hidden_at=now() where t.counselor_id=new.counselor_id and t.hidden_at is null;
  return new;
end;
$function$;
revoke all on function private.hide_trial_students_on_real_assignment() from public, anon, authenticated;

drop trigger if exists hide_trial_students_on_real_assignment on public.counselor_students;
create trigger hide_trial_students_on_real_assignment
after insert or update of counselor_id on public.counselor_students
for each row execute function private.hide_trial_students_on_real_assignment();

create or replace function public.admin_trial_counselors()
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare result jsonb;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if;
  select coalesce(pg_catalog.jsonb_agg(row_data order by since desc, counselor_id), '[]'::jsonb) into result from (
    select c.id as counselor_id, cp.created_at as since,
      pg_catalog.jsonb_build_object('counselor_id', c.id, 'full_name', c.full_name, 'since', cp.created_at,
        'students', (select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
            'student_id', s.id, 'full_name', s.full_name, 'study_field', t.study_field,
            'published_week_start', (select max(w.week_start) from public.weekly_plans w where w.student_id=s.id and w.status='published'::public.content_status),
            'has_draft', exists(select 1 from private.planner_working_drafts d where d.student_id=s.id and pg_catalog.jsonb_typeof(d.snapshot->'items')='array' and pg_catalog.jsonb_array_length(d.snapshot->'items')>0)
          ) order by (t.study_field='mathematics') desc)
          from private.trial_students t join public.profiles s on s.id=t.student_id
          where t.counselor_id=c.id and t.hidden_at is null)) as row_data
    from public.profiles c
    join public.counselor_profiles cp on cp.user_id=c.id
    where exists(select 1 from private.trial_students t where t.counselor_id=c.id and t.hidden_at is null)
  ) x;
  return result;
end;
$function$;
revoke all on function public.admin_trial_counselors() from public, anon;
grant execute on function public.admin_trial_counselors() to authenticated;

create or replace function public.admin_trial_plan(target_student uuid, target_kind text)
returns jsonb
language plpgsql
stable security definer
set search_path to ''
as $function$
declare
  trial private.trial_students%rowtype;
  student_row public.profiles%rowtype;
  plan_row public.weekly_plans%rowtype;
  draft_row private.planner_working_drafts%rowtype;
  plan jsonb;
  week jsonb;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if;
  if target_kind is null or target_kind not in ('published','draft') then raise exception 'Invalid kind'; end if;
  select * into trial from private.trial_students t where t.student_id=target_student;
  if not found then raise exception 'Not a trial student' using errcode='42501'; end if;
  select * into student_row from public.profiles p where p.id=target_student;
  if target_kind='published' then
    select * into plan_row from public.weekly_plans w where w.student_id=target_student and w.status='published'::public.content_status order by w.week_start desc, w.created_at desc limit 1;
    if not found then return null; end if;
    plan := pg_catalog.jsonb_build_object('id', plan_row.id, 'student_id', plan_row.student_id, 'week_start', plan_row.week_start, 'title', plan_row.title, 'notes', plan_row.notes, 'status', 'published', 'routines', plan_row.routines,
      'weekly_plan_items', coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', i.id, 'day_of_week', i.day_of_week, 'duration_minutes', i.duration_minutes, 'subject', i.subject, 'chapter', i.chapter, 'activity_type', i.activity_type, 'target_test_count', i.target_test_count, 'details', i.details, 'sort_order', i.sort_order) order by i.sort_order, i.id) from public.weekly_plan_items i where i.plan_id=plan_row.id), '[]'::jsonb));
    week := coalesce((select e.data from private.planner_week_extras e where e.plan_id=plan_row.id), '{}'::jsonb);
  else
    select * into draft_row from private.planner_working_drafts d where d.student_id=target_student order by d.updated_at desc limit 1;
    if not found then return null; end if;
    plan := pg_catalog.jsonb_build_object('id', 'draft-' || target_student::text, 'student_id', target_student, 'week_start', draft_row.week_start, 'title', coalesce(draft_row.snapshot->>'title', ''), 'notes', draft_row.snapshot->>'notes', 'status', 'draft',
      'routines', case when pg_catalog.jsonb_typeof(draft_row.snapshot->'routines')='array' then draft_row.snapshot->'routines' else '[]'::jsonb end,
      'weekly_plan_items', coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id', 'draft-item-' || (x.n-1)::text, 'day_of_week', coalesce((case when (x.item->>'dayOfWeek') ~ '^[0-9]+$' then (x.item->>'dayOfWeek')::integer end), 0), 'duration_minutes', coalesce((case when (x.item->>'durationMinutes') ~ '^[0-9]+$' then (x.item->>'durationMinutes')::integer end), 0), 'subject', coalesce(x.item->>'subject', ''), 'chapter', x.item->>'chapter', 'activity_type', coalesce(x.item->>'activityType', ''), 'target_test_count', (case when (x.item->>'targetTestCount') ~ '^[0-9]+$' then (x.item->>'targetTestCount')::integer end), 'details', x.item->>'details', 'sort_order', x.n-1) order by x.n)
        from pg_catalog.jsonb_array_elements(case when pg_catalog.jsonb_typeof(draft_row.snapshot->'items')='array' then draft_row.snapshot->'items' else '[]'::jsonb end) with ordinality as x(item, n)), '[]'::jsonb));
    week := case when pg_catalog.jsonb_typeof(draft_row.snapshot->'extras'->'week')='object' then draft_row.snapshot->'extras'->'week' else '{}'::jsonb end;
  end if;
  return pg_catalog.jsonb_build_object('student', pg_catalog.jsonb_build_object('full_name', student_row.full_name, 'grade', student_row.grade, 'study_field', student_row.study_field),
    'counselor_name', (select c.full_name from public.profiles c where c.id=trial.counselor_id), 'plan', plan, 'week', week);
end;
$function$;
revoke all on function public.admin_trial_plan(uuid, text) from public, anon;
grant execute on function public.admin_trial_plan(uuid, text) to authenticated;

-- Backfill: approved counselors who have never had a student.
select private.create_trial_students(c.user_id) from public.counselor_profiles c
where c.approval_status='approved' and not exists(select 1 from public.counselor_students cs where cs.counselor_id=c.user_id);

-- Leave trial students out of admin lists, counts, renewal review, sheet export and renewal state.
CREATE OR REPLACE FUNCTION public.admin_registration_directory_page(search_query text DEFAULT ''::text, province_filter text DEFAULT NULL::text, review_only boolean DEFAULT false, requested_page integer DEFAULT 1, followup_filter text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;q text;phone_query text;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 q:=pg_catalog.lower(pg_catalog.translate(pg_catalog.btrim(coalesce(search_query,'')),'يكى','یکی'));phone_query:=private.registration_search_phone(q);
 with reviews as materialized (
  select r.student_id,r.review_plan_count,
   ((r.review_plan_count-coalesce((select max(e.plan_review_plan_count) from private.student_service_events e where e.student_id=r.student_id and e.event_type='plan_review_continued' and e.plan_review_plan_count<r.review_plan_count),0))/4)::integer as rounds_without_renewal,
   cur.status as followup_status,cur.updated_at as followup_at,cur.updated_by as followup_by,
   prev.status as previous_followup_status,prev.updated_at as previous_followup_at,prev.updated_by as previous_followup_by
  from public.admin_student_plan_service_reviews() r
  left join private.renewal_followups cur on cur.student_id=r.student_id and cur.review_plan_count=r.review_plan_count
  left join lateral (select f.status,f.updated_at,f.updated_by from private.renewal_followups f where f.student_id=r.student_id and f.review_plan_count<r.review_plan_count order by f.review_plan_count desc limit 1) prev on true
 ),candidates as materialized (
  select p.id,p.full_name,coalesce(r.phone,p.phone) as phone,case when r.student_id is not null then r.province else a.province end as province,p.registration_status,r.receipt_path,p.created_at,assignment.counselor_id,reviews.review_plan_count,reviews.rounds_without_renewal,coalesce(reviews.followup_status,'not_messaged') as followup_status,reviews.followup_at,reviews.followup_by,reviews.previous_followup_status,reviews.previous_followup_at,reviews.previous_followup_by,exists(select 1 from private.student_renewal_requests rr where rr.student_id=p.id and rr.status='pending') as renewal_pending,(select min(rr.created_at) from private.student_renewal_requests rr where rr.student_id=p.id and rr.status='pending') as renewal_at
  from public.profiles p left join public.student_registrations r on r.student_id=p.id left join public.student_account_details a on a.student_id=p.id left join lateral (select cs.counselor_id from public.counselor_students cs where cs.student_id=p.id order by cs.created_at desc,cs.counselor_id limit 1) assignment on true left join reviews on reviews.student_id=p.id
  where p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id) and not exists(select 1 from private.trial_students ts where ts.student_id=p.id)
   and (province_filter is null or province_filter='' or (case when r.student_id is not null then r.province else a.province end)=province_filter)
   and (q='' or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name,''),'يكى','یکی')),q)>0 or (phone_query<>'' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and pg_catalog.strpos(private.registration_search_phone(coalesce(r.phone,p.phone,'')),phone_query)>0) or exists(select 1 from public.counselor_students cs join public.profiles counselor on counselor.id=cs.counselor_id where cs.student_id=p.id and pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(counselor.full_name,''),'يكى','یکی')),q)>0))
 ),selected as materialized (select *, (registration_status='pending' and coalesce(receipt_path,'')<>'' and counselor_id is null) as priority from candidates where (not coalesce(review_only,false) or review_plan_count is not null or renewal_pending)
   and (not coalesce(review_only,false) or coalesce(followup_filter,'')='' or (review_plan_count is not null and case followup_filter when 'leftover' then rounds_without_renewal>=2 else followup_status=followup_filter end))),stats as (select count(*)::integer as total,count(*) filter(where priority)::integer as waiting,count(*) filter(where counselor_id is null)::integer as unassigned,count(*) filter(where counselor_id is not null)::integer as assigned from selected),pagination as (select *,greatest(1,(total+9)/10) as pages,least(greatest(coalesce(requested_page,1),1),greatest(1,(total+9)/10)) as page from stats),page_rows as materialized (select s.* from selected s order by s.priority desc,(s.renewal_at is not null) desc,s.renewal_at asc,s.created_at desc,s.id limit 10 offset ((select page from pagination)-1)*10),detail as (
  select s.*,p.grade,p.study_field,p.service_course_type,p.service_course_duration_months,r.receipt_name,r.course_type,r.course_duration_months,case when r.student_id is not null then r.telegram_id else a.telegram_id end as telegram_id,case when r.student_id is not null then r.city else a.city end as city,case when r.student_id is not null then r.additional_notes else a.additional_notes end as additional_notes,(r.student_id is not null or a.student_id is not null) as has_account_details,(select pg_catalog.string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students cs join public.profiles c on c.id=cs.counselor_id where cs.student_id=s.id) as counselor_name,lp.week_start as last_plan_week_start,lp.created_at as last_plan_saved_at
  from page_rows s join public.profiles p on p.id=s.id left join public.student_registrations r on r.student_id=s.id left join public.student_account_details a on a.student_id=s.id
  left join lateral (select wp.week_start,wp.created_at from public.weekly_plans wp where wp.student_id=s.id and wp.status='published'::public.content_status order by wp.week_start desc,wp.created_at desc limit 1) lp on true
 )
 select pg_catalog.jsonb_build_object('total',pagination.total,'waiting',pagination.waiting,'unassigned',pagination.unassigned,'assigned',pagination.assigned,'page',pagination.page,'pages',pagination.pages,'review_count',(select count(*) from candidates where review_plan_count is not null or renewal_pending),'followup_counts',(select pg_catalog.jsonb_build_object('not_messaged',count(*) filter(where followup_status='not_messaged'),'messaged',count(*) filter(where followup_status='messaged'),'no_reply',count(*) filter(where followup_status='no_reply'),'leftover',count(*) filter(where rounds_without_renewal>=2)) from candidates where review_plan_count is not null),'rows',coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('student_id',d.id,'full_name',d.full_name,'phone',d.phone,'telegram_id',d.telegram_id,'grade',d.grade,'study_field',d.study_field,'province',d.province,'city',d.city,'registration_status',d.registration_status,'receipt_path',d.receipt_path,'receipt_name',d.receipt_name,'counselor_name',d.counselor_name,'counselor_id',d.counselor_id,'created_at',d.created_at,'course_type',d.course_type,'course_duration_months',d.course_duration_months,'service_course_type',d.service_course_type,'service_course_duration_months',d.service_course_duration_months,'additional_notes',d.additional_notes,'has_account_details',d.has_account_details,'review_plan_count',d.review_plan_count,'renewal_pending',d.renewal_pending,'last_plan_week_start',d.last_plan_week_start,'last_plan_saved_at',d.last_plan_saved_at,'rounds_without_renewal',d.rounds_without_renewal,'followup_status',case when d.review_plan_count is null then null else d.followup_status end,'followup_at',d.followup_at,'followup_by_name',(select x.full_name from public.profiles x where x.id=d.followup_by),'previous_followup_status',d.previous_followup_status,'previous_followup_at',d.previous_followup_at,'previous_followup_by_name',(select x.full_name from public.profiles x where x.id=d.previous_followup_by)) order by d.priority desc,(d.renewal_at is not null) desc,d.renewal_at asc,d.created_at desc,d.id) from detail d),'[]'::jsonb)) into result from pagination;return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_dashboard_counts()
 RETURNS TABLE(users bigint, students bigint, counselors bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
  raise exception 'Admin only' using errcode='42501';
 end if;
 return query select count(*),count(*) filter(where p.role='student'),count(*) filter(where p.role='counselor') from public.profiles p where not exists(select 1 from private.trial_students ts where ts.student_id=p.id);
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_student_plan_service_reviews()
 RETURNS TABLE(student_id uuid, published_plan_count integer, review_plan_count integer, latest_week_start date, latest_plan_updated_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Admin only';
  end if;

  return query
  with published as (
    select
      p.student_id,
      count(*)::integer as plan_count,
      (count(*)::integer / 4) * 4 as review_count,
      max(p.week_start) as latest_week_start,
      max(p.updated_at) as latest_plan_updated_at
    from public.weekly_plans p
    join public.profiles student
      on student.id = p.student_id
      and student.role = 'student'
      and student.registration_status = 'active'
      and not exists(select 1 from private.trial_students ts where ts.student_id = student.id)
    where p.status = 'published'::public.content_status
    group by p.student_id
  )
  select
    published.student_id,
    published.plan_count,
    published.review_count,
    published.latest_week_start,
    published.latest_plan_updated_at
  from published
  where published.review_count >= 4
    and not exists (select 1 from public.counselor_students cs join private.renewal_exempt_counselors x on x.counselor_id=cs.counselor_id where cs.student_id=published.student_id and not exists (select 1 from private.renewal_exempt_student_overrides o where o.student_id=cs.student_id))
    and not exists (
      select 1
      from private.student_service_events event
      where event.student_id = published.student_id
        and event.event_type = 'plan_review_continued'
        and event.plan_review_plan_count = published.review_count
    )
  order by published.latest_plan_updated_at desc, published.student_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_user_directory_page_with_status(search_query text DEFAULT ''::text, requested_page integer DEFAULT 1, account_filter text DEFAULT 'all'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;q text;phone_query text;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Only administrators can list users' using errcode='42501';end if;
 if account_filter is null or account_filter not in ('all','active','blocked') then raise exception 'Invalid account filter';end if;
 q:=pg_catalog.lower(pg_catalog.translate(pg_catalog.left(pg_catalog.btrim(coalesce(search_query,'')),120),'يكى','یکی'));phone_query:=private.registration_search_phone(q);
 with candidates as materialized (
  select p.id,p.full_name,p.role,p.grade,p.created_at,a.email::text as email,exists(select 1 from private.student_account_blocks b where b.student_id=p.id) as blocked,(select b.state from private.student_account_blocks b where b.student_id=p.id) as block_state
  from public.profiles p left join auth.users a on a.id=p.id
  where not exists(select 1 from private.trial_students ts where ts.student_id=p.id) and (account_filter='all' or (account_filter='blocked')=exists(select 1 from private.student_account_blocks b where b.student_id=p.id))
   and (q='' or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name,''),'يكى','یکی')),q)>0 or pg_catalog.strpos(pg_catalog.lower(coalesce(a.email::text,'')),q)>0 or (phone_query<>'' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and (pg_catalog.strpos(private.registration_search_phone(coalesce(p.phone,'')),phone_query)>0 or pg_catalog.strpos(private.registration_search_phone(coalesce(a.phone::text,'')),phone_query)>0)))
 ),stats as (select count(*)::integer as total from candidates),pagination as (select total,greatest(1,(total+9)/10) as pages,least(greatest(coalesce(requested_page,1),1),greatest(1,(total+9)/10)) as page from stats),page_rows as (select c.* from candidates c order by c.created_at desc,c.id limit 10 offset ((select page from pagination)-1)*10)
 select pg_catalog.jsonb_build_object('total',pagination.total,'page',pagination.page,'pages',pagination.pages,'rows',coalesce((select pg_catalog.jsonb_agg(pg_catalog.to_jsonb(r) order by r.created_at desc,r.id) from page_rows r),'[]'::jsonb)) into result from pagination;return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.admin_user_directory_page(search_query text DEFAULT ''::text, requested_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb; q text; phone_query text;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Only administrators can list users' using errcode = '42501';
  end if;
  q := pg_catalog.lower(pg_catalog.translate(pg_catalog.left(pg_catalog.btrim(coalesce(search_query, '')), 120), 'يكى', 'یکی'));
  phone_query := private.registration_search_phone(q);

  with candidates as materialized (
    select p.id, p.full_name, p.role, p.grade, p.created_at, a.email::text as email
    from public.profiles p left join auth.users a on a.id = p.id
    where not exists(select 1 from private.trial_students ts where ts.student_id=p.id) and (q = ''
      or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name, ''), 'يكى', 'یکی')), q) > 0
      or pg_catalog.strpos(pg_catalog.lower(coalesce(a.email::text, '')), q) > 0
      or (phone_query <> '' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and (
        pg_catalog.strpos(private.registration_search_phone(coalesce(p.phone, '')), phone_query) > 0
        or pg_catalog.strpos(private.registration_search_phone(coalesce(a.phone::text, '')), phone_query) > 0
      )))
  ), stats as (
    select count(*)::integer as total from candidates
  ), pagination as (
    select total, greatest(1, (total + 9) / 10) as pages,
      least(greatest(coalesce(requested_page, 1), 1), greatest(1, (total + 9) / 10)) as page
    from stats
  ), page_rows as (
    select c.* from candidates c order by c.created_at desc, c.id
    limit 10 offset ((select page from pagination) - 1) * 10
  )
  select pg_catalog.jsonb_build_object(
    'total', pagination.total, 'page', pagination.page, 'pages', pagination.pages,
    'rows', coalesce((select pg_catalog.jsonb_agg(pg_catalog.to_jsonb(r) order by r.created_at desc, r.id) from page_rows r), '[]'::jsonb)
  ) into result from pagination;
  return result;
end; $function$;

CREATE OR REPLACE FUNCTION public.admin_list_users()
 RETURNS TABLE(id uuid, full_name text, role app_role, grade smallint, created_at timestamp with time zone, email text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then
    raise exception 'Only administrators can list users' using errcode = '42501';
  end if;

  return query
  select
    profiles.id,
    profiles.full_name,
    profiles.role,
    profiles.grade,
    profiles.created_at,
    auth_users.email::text
  from public.profiles as profiles
  left join auth.users as auth_users on auth_users.id = profiles.id
  where not exists(select 1 from private.trial_students ts where ts.student_id = profiles.id)
  order by profiles.created_at desc;
end;
$function$;

CREATE OR REPLACE FUNCTION public.registration_directory()
 RETURNS TABLE(student_id uuid, full_name text, phone text, telegram_id text, grade smallint, study_field study_field, province text, city text, registration_status text, receipt_path text, receipt_name text, counselor_name text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 return query select p.id,p.full_name,coalesce(r.phone,p.phone),r.telegram_id,p.grade,p.study_field,r.province,r.city,p.registration_status,r.receipt_path,r.receipt_name,(select string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students a join public.profiles c on c.id=a.counselor_id where a.student_id=p.id and ((select private.current_user_role())='admin' or a.counselor_id=(select auth.uid()))),p.created_at from public.profiles p left join public.student_registrations r on r.student_id=p.id where p.role='student' and not exists(select 1 from private.trial_students ts where ts.student_id=p.id) and ((select private.current_user_role())='admin' or exists(select 1 from public.counselor_students a where a.student_id=p.id and a.counselor_id=(select auth.uid()))) order by p.created_at desc,p.id;
end;$function$;

CREATE OR REPLACE FUNCTION public.sheet_export_snapshot(hash_value text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare credential public.google_sheet_export_tokens%rowtype;students jsonb;subject_name text;
begin
 select * into credential from public.google_sheet_export_tokens t where t.token_hash=hash_value and t.revoked_at is null and t.expires_at>now();
 if credential.id is null or credential.scope <> 'admin' then raise exception 'Invalid export credential' using errcode='28000';end if;
 if not exists(select 1 from public.profiles issuer where issuer.id=credential.issued_by and issuer.role='admin') then raise exception 'Invalid export credential' using errcode='28000';end if;
 select p.full_name into subject_name from public.profiles p where p.id=credential.subject_id and p.role::text=credential.scope;
 if not found or (credential.scope='counselor' and not exists(select 1 from public.counselor_profiles c where c.user_id=credential.subject_id and c.approval_status='approved'))then raise exception 'Invalid export credential' using errcode='28000';end if;
 select coalesce(jsonb_agg(jsonb_build_object('student_id',p.id,'full_name',p.full_name,'phone',coalesce(r.phone,p.phone),'telegram_id',r.telegram_id,'grade',p.grade,'study_field',p.study_field,'province',r.province,'city',r.city,'registration_status',p.registration_status,'receipt_name',r.receipt_name,'has_receipt',r.receipt_path is not null,'counselor_name',(select string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students a join public.profiles c on c.id=a.counselor_id where a.student_id=p.id and (credential.scope='admin' or a.counselor_id=credential.subject_id))) order by p.created_at desc,p.id),'[]'::jsonb) into students from public.profiles p left join public.student_registrations r on r.student_id=p.id where p.role='student' and not exists(select 1 from private.trial_students ts where ts.student_id=p.id) and (credential.scope='admin' or exists(select 1 from public.counselor_students a where a.student_id=p.id and a.counselor_id=credential.subject_id));
 return jsonb_build_object('schema_version',1,'scope',credential.scope,'subject_id',credential.subject_id,'subject_name',subject_name,'expires_at',credential.expires_at,'generated_at',now(),'students',students);
end;$function$;

CREATE OR REPLACE FUNCTION private.student_renewal_state(target_student uuid)
 RETURNS TABLE(plans_since integer, state text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 with c as (
  select greatest(
   coalesce((select r.approved_at from public.student_registrations r where r.student_id=target_student),'-infinity'::timestamptz),
   coalesce((select max(q.reviewed_at) from private.student_renewal_requests q where q.student_id=target_student and q.status='reviewed'),'-infinity'::timestamptz),
  coalesce((select max(e.occurred_at) from private.student_service_events e where e.student_id=target_student and e.event_type in ('plan_review_continued','resumed','course_resumed','course_activated')),'-infinity'::timestamptz)
  ) as start_at
 ), n as (
  select count(*)::int as k from public.weekly_plans w, c
  where w.student_id=target_student and w.status='published' and w.created_at>=c.start_at
 )
 select n.k,
  case
   when exists(select 1 from private.trial_students ts where ts.student_id=target_student) then 'ok'
   when exists(select 1 from public.counselor_students cs join private.renewal_exempt_counselors x on x.counselor_id=cs.counselor_id where cs.student_id=target_student and not exists (select 1 from private.renewal_exempt_student_overrides o where o.student_id=cs.student_id)) then 'ok'
   when exists(select 1 from private.student_renewal_requests q where q.student_id=target_student and q.status='pending') then 'pending'
   when n.k>=4 then 'due'
   when exists(select 1 from private.student_renewal_requests q where q.student_id=target_student and q.status='reviewed') then 'renewed'
   else 'ok'
  end
 from n;
$function$;