-- 286: renewal follow-up status per review round (Sahar/owner, 2026-12-26).
-- A round is every 4 published plans (admin_student_plan_service_reviews.review_plan_count).
-- Each round starts as «پیام داده نشده»; leftovers show how many rounds passed without renewal.
-- Rollback: supabase/rollbacks/286_renewal_followups.rollback.sql (keeps the table and its rows).
create table if not exists private.renewal_followups (
  student_id uuid not null references public.profiles(id) on delete cascade,
  review_plan_count integer not null check (review_plan_count >= 4 and review_plan_count % 4 = 0),
  status text not null check (status in ('not_messaged','messaged','no_reply')),
  updated_by uuid references public.profiles(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (student_id, review_plan_count)
);
alter table private.renewal_followups enable row level security;
revoke all on private.renewal_followups from public, anon, authenticated;

create or replace function public.admin_set_renewal_followup(target_student_id uuid, target_review_plan_count integer, new_status text)
returns jsonb language plpgsql security definer set search_path to '' as $f$
declare row_out private.renewal_followups%rowtype;
begin
  if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501'; end if;
  if new_status is null or new_status not in ('not_messaged','messaged','no_reply') then raise exception 'Invalid status' using errcode='22023'; end if;
  if not exists (select 1 from public.admin_student_plan_service_reviews() r where r.student_id=target_student_id and r.review_plan_count=target_review_plan_count) then
    raise exception 'Review round changed' using errcode='40001';
  end if;
  insert into private.renewal_followups(student_id,review_plan_count,status,updated_by,updated_at)
  values (target_student_id,target_review_plan_count,new_status,(select auth.uid()),now())
  on conflict (student_id,review_plan_count) do update set status=excluded.status,updated_by=excluded.updated_by,updated_at=excluded.updated_at
  returning * into row_out;
  return jsonb_build_object('status',row_out.status,'updated_at',row_out.updated_at);
end; $f$;
revoke all on function public.admin_set_renewal_followup(uuid,integer,text) from public, anon;
grant execute on function public.admin_set_renewal_followup(uuid,integer,text) to authenticated;

drop function public.admin_registration_directory_page(text, text, boolean, integer);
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
  where p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id)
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
revoke all on function public.admin_registration_directory_page(text,text,boolean,integer,text) from public, anon;
grant execute on function public.admin_registration_directory_page(text,text,boolean,integer,text) to authenticated;
notify pgrst, 'reload schema';
