-- 280: Sahar's requests (2026-12-24, mockups approved 21:53).
-- * Renewal review list: each row carries the student's latest published plan
--   (week_start, created_at) so admins can tell the student the plan dates.
--   No counselling-session dates are stored; the plan's save day is the proxy.
-- * content_manager_exam_pdfs: question PDF, explanation PDF and answer key of every
--   published booklet exam, for the content manager ONLY (not admins, not counselors).
-- No data is changed.

CREATE OR REPLACE FUNCTION public.admin_registration_directory_page(search_query text DEFAULT ''::text, province_filter text DEFAULT NULL::text, review_only boolean DEFAULT false, requested_page integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb;q text;phone_query text;
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only';end if;
 q:=pg_catalog.lower(pg_catalog.translate(pg_catalog.btrim(coalesce(search_query,'')),'يكى','یکی'));phone_query:=private.registration_search_phone(q);
 with reviews as materialized (select r.student_id,r.review_plan_count from public.admin_student_plan_service_reviews() r),candidates as materialized (
  select p.id,p.full_name,coalesce(r.phone,p.phone) as phone,case when r.student_id is not null then r.province else a.province end as province,p.registration_status,r.receipt_path,p.created_at,assignment.counselor_id,reviews.review_plan_count,exists(select 1 from private.student_renewal_requests rr where rr.student_id=p.id and rr.status='pending') as renewal_pending,(select min(rr.created_at) from private.student_renewal_requests rr where rr.student_id=p.id and rr.status='pending') as renewal_at
  from public.profiles p left join public.student_registrations r on r.student_id=p.id left join public.student_account_details a on a.student_id=p.id left join lateral (select cs.counselor_id from public.counselor_students cs where cs.student_id=p.id order by cs.created_at desc,cs.counselor_id limit 1) assignment on true left join reviews on reviews.student_id=p.id
  where p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id)
   and (province_filter is null or province_filter='' or (case when r.student_id is not null then r.province else a.province end)=province_filter)
   and (q='' or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(p.full_name,''),'يكى','یکی')),q)>0 or (phone_query<>'' and q ~ '^[0-9۰-۹٠-٩+()[:space:]-]+$' and pg_catalog.strpos(private.registration_search_phone(coalesce(r.phone,p.phone,'')),phone_query)>0) or exists(select 1 from public.counselor_students cs join public.profiles counselor on counselor.id=cs.counselor_id where cs.student_id=p.id and pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(counselor.full_name,''),'يكى','یکی')),q)>0))
 ),selected as materialized (select *, (registration_status='pending' and coalesce(receipt_path,'')<>'' and counselor_id is null) as priority from candidates where not coalesce(review_only,false) or review_plan_count is not null or renewal_pending),stats as (select count(*)::integer as total,count(*) filter(where priority)::integer as waiting,count(*) filter(where counselor_id is null)::integer as unassigned,count(*) filter(where counselor_id is not null)::integer as assigned from selected),pagination as (select *,greatest(1,(total+9)/10) as pages,least(greatest(coalesce(requested_page,1),1),greatest(1,(total+9)/10)) as page from stats),page_rows as materialized (select s.* from selected s order by s.priority desc,(s.renewal_at is not null) desc,s.renewal_at asc,s.created_at desc,s.id limit 10 offset ((select page from pagination)-1)*10),detail as (
  select s.*,p.grade,p.study_field,p.service_course_type,p.service_course_duration_months,r.receipt_name,r.course_type,r.course_duration_months,case when r.student_id is not null then r.telegram_id else a.telegram_id end as telegram_id,case when r.student_id is not null then r.city else a.city end as city,case when r.student_id is not null then r.additional_notes else a.additional_notes end as additional_notes,(r.student_id is not null or a.student_id is not null) as has_account_details,(select pg_catalog.string_agg(c.full_name,'، ' order by c.full_name) from public.counselor_students cs join public.profiles c on c.id=cs.counselor_id where cs.student_id=s.id) as counselor_name,lp.week_start as last_plan_week_start,lp.created_at as last_plan_saved_at
  from page_rows s join public.profiles p on p.id=s.id left join public.student_registrations r on r.student_id=s.id left join public.student_account_details a on a.student_id=s.id
  left join lateral (select wp.week_start,wp.created_at from public.weekly_plans wp where wp.student_id=s.id and wp.status='published'::public.content_status order by wp.week_start desc,wp.created_at desc limit 1) lp on true
 )
 select pg_catalog.jsonb_build_object('total',pagination.total,'waiting',pagination.waiting,'unassigned',pagination.unassigned,'assigned',pagination.assigned,'page',pagination.page,'pages',pagination.pages,'review_count',(select count(*) from candidates where review_plan_count is not null or renewal_pending),'rows',coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('student_id',d.id,'full_name',d.full_name,'phone',d.phone,'telegram_id',d.telegram_id,'grade',d.grade,'study_field',d.study_field,'province',d.province,'city',d.city,'registration_status',d.registration_status,'receipt_path',d.receipt_path,'receipt_name',d.receipt_name,'counselor_name',d.counselor_name,'counselor_id',d.counselor_id,'created_at',d.created_at,'course_type',d.course_type,'course_duration_months',d.course_duration_months,'service_course_type',d.service_course_type,'service_course_duration_months',d.service_course_duration_months,'additional_notes',d.additional_notes,'has_account_details',d.has_account_details,'review_plan_count',d.review_plan_count,'renewal_pending',d.renewal_pending,'last_plan_week_start',d.last_plan_week_start,'last_plan_saved_at',d.last_plan_saved_at) order by d.priority desc,(d.renewal_at is not null) desc,d.renewal_at asc,d.created_at desc,d.id) from detail d),'[]'::jsonb)) into result from pagination;return result;
end;$function$;

create or replace function public.content_manager_exam_pdfs(search_query text default '', requested_page integer default 1)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare q text; result jsonb;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role
 then raise exception 'Content manager only' using errcode = '42501'; end if;
 q := pg_catalog.lower(pg_catalog.translate(pg_catalog.btrim(coalesce(search_query, '')), 'يكى', 'یکی'));
 with exams as materialized (
  select e.id, e.title, e.starts_at
  from public.exams e
  where e.status = 'published' and e.mode = 'booklet'
    and exists (select 1 from public.exam_booklets b where b.exam_id = e.id)
    and (q = '' or pg_catalog.strpos(pg_catalog.lower(pg_catalog.translate(coalesce(e.title, ''), 'يكى', 'یکی')), q) > 0)
 ), pagination as (
  select count(*)::integer as total, greatest(1, (count(*)::integer + 9) / 10) as pages,
   least(greatest(coalesce(requested_page, 1), 1), greatest(1, (count(*)::integer + 9) / 10)) as page
  from exams
 ), page_exams as (
  select x.* from exams x order by x.starts_at desc nulls last, x.id
  limit 10 offset ((select page from pagination) - 1) * 10
 )
 select pg_catalog.jsonb_build_object('total', p.total, 'pages', p.pages, 'page', p.page,
  'exams', coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
    'id', x.id, 'title', x.title, 'starts_at', x.starts_at,
    'booklets', coalesce((select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
      'id', b.id, 'title', b.title, 'question_count', b.question_count,
      'start_question_number', b.start_question_number,
      'pdf_url', nullif(pg_catalog.btrim(b.pdf_url), ''),
      'explanation_pdf_url', nullif(pg_catalog.btrim(b.explanation_pdf_url), ''),
      'key_answers', b.key_answers) order by b.sort_order, b.id)
     from public.exam_booklets b where b.exam_id = x.id), '[]'::jsonb))
   order by x.starts_at desc nulls last, x.id) from page_exams x), '[]'::jsonb))
 into result from pagination p;
 return result;
end $$;

revoke all on function public.content_manager_exam_pdfs(text, integer) from public, anon;
grant execute on function public.content_manager_exam_pdfs(text, integer) to authenticated;

notify pgrst, 'reload schema';
