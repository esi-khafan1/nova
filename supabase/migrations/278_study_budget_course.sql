-- 278: optional course (دوره) on annual-budget SUBJECT rows (Yas list, approved 01:44 2026-12-24).
-- Review parts never carry one. The list is mirrored in lib/study-budget.ts (budgetCourses).
alter table private.study_budget_entries add column if not exists course text;
alter table private.study_budget_entries add constraint study_budget_entries_course_check
 check (course is null or (kind = 'subject' and course = any(array['سالیانه شروع از مرداد','سالیانه شروع از مهر','بیگ بنگ','دوره CPR','فینیتو','نهایی','مینی سالیانه','مرور سریع'])));

CREATE OR REPLACE FUNCTION public.study_budget_save(target_student uuid, base_budget uuid, payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 current_id uuid; new_id uuid; s date; e date; m jsonb; x jsonb; i integer := 0; prev_end date;
 n_months integer; ch text[]; dn text[]; k text; subj text; gr smallint; tt integer; tm integer; ttl text; nt text; crs text;
begin
 if private.study_budget_access(target_student) is distinct from 'counselor' then raise exception 'Not allowed' using errcode = '42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended('study_budget:' || target_student::text, 0));
 select id into current_id from private.study_budgets where student_id = target_student and superseded_at is null;
 if current_id is distinct from base_budget then raise exception 'Budget changed elsewhere' using errcode = '40001'; end if;
 if payload is null or jsonb_typeof(payload) <> 'object' or jsonb_typeof(payload->'months') <> 'array' or jsonb_typeof(payload->'entries') <> 'array'
  or pg_column_size(payload) > 400000 then raise exception 'Invalid budget' using errcode = '22023'; end if;
 begin s := (payload->>'start_date')::date; e := (payload->>'end_date')::date;
 exception when others then raise exception 'Invalid budget dates' using errcode = '22023'; end;
 if s is null or e is null or e <= s or e - s > 450 then raise exception 'Invalid budget dates' using errcode = '22023'; end if;
 n_months := jsonb_array_length(payload->'months');
 if n_months < 1 or n_months > 16 or jsonb_array_length(payload->'entries') > 600 then raise exception 'Invalid budget size' using errcode = '22023'; end if;

 if current_id is not null then
  update private.study_budgets set superseded_at = now() where id = current_id;
 end if;
 insert into private.study_budgets(student_id, counselor_id, start_date, end_date)
  values (target_student, (select auth.uid()), s, e) returning id into new_id;

 prev_end := s - 1;
 for m in select value from jsonb_array_elements(payload->'months') with ordinality t(value, ord) order by ord loop
  if (m->>'index')::integer is distinct from i or (m->>'starts_on')::date is distinct from prev_end + 1 then
   raise exception 'Months must be contiguous' using errcode = '22023'; end if;
  insert into private.study_budget_months(budget_id, month_index, starts_on, ends_on)
   values (new_id, i, (m->>'starts_on')::date, (m->>'ends_on')::date);
  prev_end := (m->>'ends_on')::date; i := i + 1;
 end loop;
 if prev_end is distinct from e - 1 then raise exception 'Months must end the day before the end date' using errcode = '22023'; end if;

 i := 0;
 for x in select value from jsonb_array_elements(payload->'entries') with ordinality t(value, ord) order by ord loop
  k := x->>'kind'; subj := btrim(x->>'subject'); ttl := nullif(btrim(coalesce(x->>'title','')), '');
  nt := nullif(btrim(coalesce(x->>'note','')), '');
  if char_length(nt) > 500 then raise exception 'Budget note too long' using errcode = '22023'; end if;
  crs := nullif(btrim(coalesce(x->>'course','')), '');
  begin gr := (x->>'grade')::smallint; tt := coalesce((x->>'target_tests')::integer, 0); tm := coalesce((x->>'target_minutes')::integer, 0);
  exception when others then raise exception 'Invalid budget entry' using errcode = '22023'; end;
  if jsonb_typeof(coalesce(x->'chapters','[]'::jsonb)) <> 'array' or jsonb_typeof(coalesce(x->'done_chapters','[]'::jsonb)) <> 'array'
   or jsonb_array_length(coalesce(x->'chapters','[]'::jsonb)) > 80 then raise exception 'Invalid budget entry' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct v), '{}') into ch from jsonb_array_elements_text(coalesce(x->'chapters','[]'::jsonb)) v;
  select coalesce(array_agg(distinct v), '{}') into dn from jsonb_array_elements_text(coalesce(x->'done_chapters','[]'::jsonb)) v where v = any(ch);
  if k = 'subject' then ttl := null; else crs := null; end if;
  if crs is not null and not crs = any(array['سالیانه شروع از مرداد','سالیانه شروع از مهر','بیگ بنگ','دوره CPR','فینیتو','نهایی','مینی سالیانه','مرور سریع']) then raise exception 'Unknown course' using errcode = '22023'; end if;
  -- subject/grade must come from this student's catalog, and every chapter from that subject.
  if not exists (select 1 from private.study_budget_catalog_rows(target_student) r where r.subject = subj and r.grade = gr)
   or exists (select 1 from unnest(ch) c where not exists (select 1 from private.study_budget_catalog_rows(target_student) r where r.subject = subj and r.grade = gr and r.chapter = c))
  then raise exception 'Subject or chapter is not in the catalog' using errcode = '22023'; end if;
  insert into private.study_budget_entries(budget_id, month_index, kind, title, subject, grade, chapters, done_chapters, target_tests, target_minutes, sort_order, note, course)
   values (new_id, (x->>'month_index')::smallint, k, ttl, subj, gr, ch, dn, tt, tm, i, nt, crs);
  i := i + 1;
 end loop;
 -- The same subject may appear twice in a month only with separate chapters
 -- (e.g. «زیست دوازدهم: فصل ۴» and «زیست جانوری»), so ticks never count twice.
 if exists (select 1 from private.study_budget_entries a join private.study_budget_entries b
   on b.budget_id = a.budget_id and b.month_index = a.month_index and b.subject = a.subject and b.grade = a.grade and b.id > a.id
   where a.budget_id = new_id and a.kind = 'subject' and b.kind = 'subject'
     and (cardinality(a.chapters) = 0 or cardinality(b.chapters) = 0 or a.chapters && b.chapters))
 then raise exception 'Same subject twice in a month needs separate chapters' using errcode = '22023'; end if;
 return new_id;
end; $function$
;

CREATE OR REPLACE FUNCTION public.study_budget_get(target_student uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare access text := private.study_budget_access(target_student); b private.study_budgets; result jsonb;
begin
 if access is null then raise exception 'Not allowed' using errcode = '42501'; end if;
 select * into b from private.study_budgets where student_id = target_student and superseded_at is null;
 if b.id is null then return null; end if;
 with ticks as (
  select i.subject, i.source_grade, i.chapter, (p.week_start + i.day_of_week)::date as day,
         coalesce(c.completed_minutes, i.duration_minutes)::integer as minutes,
         case when i.activity_type = 'practice_tests' then coalesce(c.completed_test_count, i.target_test_count, 0) else 0 end::integer as tests
  from public.weekly_plan_item_completions c
  join public.weekly_plan_items i on i.id = c.item_id
  join public.weekly_plans p on p.id = i.plan_id
  where c.student_id = target_student and p.student_id = target_student and p.status = 'published'
    and (p.week_start + i.day_of_week) between b.start_date and b.end_date
 )
 select jsonb_build_object(
  'id', b.id, 'start_date', b.start_date, 'end_date', b.end_date, 'updated_at', b.updated_at, 'viewer', access,
  'months', coalesce((select jsonb_agg(jsonb_build_object('index', m.month_index, 'starts_on', m.starts_on, 'ends_on', m.ends_on) order by m.month_index)
             from private.study_budget_months m where m.budget_id = b.id), '[]'::jsonb),
  'entries', coalesce((select jsonb_agg(jsonb_build_object(
      'id', e.id, 'month_index', e.month_index, 'kind', e.kind, 'title', e.title, 'subject', e.subject, 'grade', e.grade,
      'chapters', to_jsonb(e.chapters), 'done_chapters', to_jsonb(e.done_chapters),
      'target_tests', e.target_tests, 'target_minutes', e.target_minutes, 'note', e.note, 'course', e.course,
      'actual_minutes', coalesce(a.minutes, 0), 'actual_tests', coalesce(a.tests, 0),
      'daily', coalesce(d.series, '[]'::jsonb)) order by e.month_index, e.kind = 'review', e.sort_order, e.id)
     from private.study_budget_entries e
     join private.study_budget_months m on m.budget_id = e.budget_id and m.month_index = e.month_index
     left join lateral (
      select sum(t.minutes)::bigint as minutes, sum(t.tests)::bigint as tests from ticks t
      where t.subject = e.subject and t.source_grade = e.grade and t.day between m.starts_on and m.ends_on
        and (cardinality(e.chapters) = 0 or t.chapter = any(e.chapters))
     ) a on true
     -- Same ticks, per day: one point for each day in the month that has a tick,
     -- carrying the running (cumulative) minutes/tests up to and including that
     -- day, so the last point equals actual_minutes/actual_tests.
     left join lateral (
      select jsonb_agg(jsonb_build_object('day', g.day, 'minutes', g.cum_minutes, 'tests', g.cum_tests) order by g.day) as series
      from (
       select x.day, sum(x.minutes) over w as cum_minutes, sum(x.tests) over w as cum_tests
       from (select t.day, sum(t.minutes)::bigint as minutes, sum(t.tests)::bigint as tests from ticks t
             where t.subject = e.subject and t.source_grade = e.grade and t.day between m.starts_on and m.ends_on
               and (cardinality(e.chapters) = 0 or t.chapter = any(e.chapters))
             group by t.day) x
       window w as (order by x.day rows between unbounded preceding and current row)
      ) g
     ) d on true
     where e.budget_id = b.id), '[]'::jsonb)
 ) into result;
 return result;
end; $function$
;
