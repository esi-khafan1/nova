-- 285: study budget counts a multi-chapter review box ('A + B + C') toward each chapter, split evenly.
-- Rollback: supabase/rollbacks/285_budget_multi_chapter_review.rollback.sql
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
 with raw as (
  select i.subject, i.source_grade, i.chapter, i.activity_type, (p.week_start + i.day_of_week)::date as day,
         coalesce(c.completed_minutes, i.duration_minutes)::integer as minutes,
         case when i.activity_type = 'practice_tests' then coalesce(c.completed_test_count, i.target_test_count, 0) else 0 end::integer as tests
  from public.weekly_plan_item_completions c
  join public.weekly_plan_items i on i.id = c.item_id
  join public.weekly_plans p on p.id = i.plan_id
  where c.student_id = target_student and p.student_id = target_student and p.status = 'published'
    and (p.week_start + i.day_of_week) between b.start_date and b.end_date
 ), ticks as (
  -- A review box may cover several chapters, stored as 'A + B + C' (Yas, 2026-12-26).
  -- Its time and tests are split evenly between them; the remainder goes to the first.
  select r.subject, r.source_grade, s.chapter, r.day,
         (r.minutes / s.cnt + case when s.n = 1 then r.minutes % s.cnt else 0 end)::integer as minutes,
         (r.tests / s.cnt + case when s.n = 1 then r.tests % s.cnt else 0 end)::integer as tests
  from raw r
  cross join lateral (
   select x.chapter, x.n, count(*) over ()::integer as cnt
   from unnest(case when r.activity_type = 'review' and r.chapter like '% + %'
                    then string_to_array(r.chapter, ' + ') else array[r.chapter] end) with ordinality as x(chapter, n)
  ) s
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
end; $function$;
notify pgrst, 'reload schema';
