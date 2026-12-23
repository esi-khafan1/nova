-- 277: «زیست جانوری» in the annual budget (Yas, 2026-12-24, mockup approved 01:29).
-- * The budget catalog offers «زیست جانوری» after the grade-12 biology chapters
--   (experimental-sciences students); the weekly plan offers it from lib/study-catalog.ts.
-- * A subject may appear twice in one month when the rows' chapters don't overlap,
--   so a counselor can track جانوری on its own row. The one-row-per-subject unique
--   index is replaced by that check in study_budget_save. No data is changed.

drop index if exists private.study_budget_entries_one_subject;

CREATE OR REPLACE FUNCTION private.study_budget_catalog_rows(target_student uuid)
 RETURNS TABLE(subject text, grade smallint, chapter text, first_page integer, chapter_no numeric)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 with s as (
  select case when p.grade = 9 then 'all' else p.study_field::text end as field,
         case when p.grade = 9 then array['9'] when p.grade between 10 and 12 then array['10','11','12'] else array[]::text[] end as grades
  from public.profiles p where p.id = target_student and p.role = 'student'
 ), e as (select max(t.edition) as edition from private.planner_topic_bank t)
 select t.subject, t.grade::smallint, t.chapter, min(t.page_start),
  case when translate(t.chapter,'۰۱۲۳۴۵۶۷۸۹','0123456789') ~ '^(فصل|درس|بخش|مبحث) *[0-9]+'
   then substring(translate(t.chapter,'۰۱۲۳۴۵۶۷۸۹','0123456789') from '[0-9]+')::numeric end
 from private.planner_topic_bank t, s, e
 where s.field is not null and t.edition = e.edition and t.study_field = s.field and t.grade = any(s.grades)
   and not t.hidden_from_selection
 group by t.subject, t.grade, t.chapter
 union all
 -- «زیست جانوری» (277): a cross-book biology topic placed after the grade-12 chapters.
 select 'زیست‌شناسی ۳', 12::smallint, 'زیست جانوری', null::integer, 1000::numeric
 from s where s.field = 'experimental_sciences' and '12' = any(s.grades);
$function$
;

CREATE OR REPLACE FUNCTION public.study_budget_save(target_student uuid, base_budget uuid, payload jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 current_id uuid; new_id uuid; s date; e date; m jsonb; x jsonb; i integer := 0; prev_end date;
 n_months integer; ch text[]; dn text[]; k text; subj text; gr smallint; tt integer; tm integer; ttl text; nt text;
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
  begin gr := (x->>'grade')::smallint; tt := coalesce((x->>'target_tests')::integer, 0); tm := coalesce((x->>'target_minutes')::integer, 0);
  exception when others then raise exception 'Invalid budget entry' using errcode = '22023'; end;
  if jsonb_typeof(coalesce(x->'chapters','[]'::jsonb)) <> 'array' or jsonb_typeof(coalesce(x->'done_chapters','[]'::jsonb)) <> 'array'
   or jsonb_array_length(coalesce(x->'chapters','[]'::jsonb)) > 80 then raise exception 'Invalid budget entry' using errcode = '22023'; end if;
  select coalesce(array_agg(distinct v), '{}') into ch from jsonb_array_elements_text(coalesce(x->'chapters','[]'::jsonb)) v;
  select coalesce(array_agg(distinct v), '{}') into dn from jsonb_array_elements_text(coalesce(x->'done_chapters','[]'::jsonb)) v where v = any(ch);
  if k = 'subject' then ttl := null; end if;
  -- subject/grade must come from this student's catalog, and every chapter from that subject.
  if not exists (select 1 from private.study_budget_catalog_rows(target_student) r where r.subject = subj and r.grade = gr)
   or exists (select 1 from unnest(ch) c where not exists (select 1 from private.study_budget_catalog_rows(target_student) r where r.subject = subj and r.grade = gr and r.chapter = c))
  then raise exception 'Subject or chapter is not in the catalog' using errcode = '22023'; end if;
  insert into private.study_budget_entries(budget_id, month_index, kind, title, subject, grade, chapters, done_chapters, target_tests, target_minutes, sort_order, note)
   values (new_id, (x->>'month_index')::smallint, k, ttl, subj, gr, ch, dn, tt, tm, i, nt);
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
