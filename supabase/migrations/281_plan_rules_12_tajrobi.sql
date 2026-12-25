-- 281: Plan-writing rules for grade 12 «تجربی» students (owner, 2026-12-25).
-- A plan that breaks a rule cannot be published. Mirrors lib/plan-rules.ts; keep both in sync.
-- Applies to weeks starting on or after 2026-12-26 only. Rollback: supabase/rollbacks/281_plan_rules_12_tajrobi.rollback.sql

create or replace function private.planner_rule_group(subject text)
returns text language sql immutable set search_path to '' as $$
 select case
  when btrim(subject) ~ '^زیست‌شناسی( [۱۲۳])?$' then 'bio'
  when btrim(subject) ~ '^فیزیک( [۱۲۳])?$' then 'phys'
  when btrim(subject) ~ '^شیمی( [۱۲۳])?$' then 'chem'
  when btrim(subject) ~ '^ریاضی( [۱۲۳])?$' then 'math'
  when btrim(subject) ~ '^(فارسی|عربی زبان قرآن|تعلیمات دینی|زبان خارجی)( [۱۲۳])?$' then 'general'
 end $$;
revoke all on function private.planner_rule_group(text) from public, anon, authenticated;

create or replace function private.planner_validate_plan_rules(target_student_id uuid, target_week_start date, snapshot jsonb)
returns void language plpgsql stable security definer set search_path to '' as $function$
declare
 field text; grade integer; n integer; i integer; j integer; k integer;
 dys integer[] := '{}'; subj text[] := '{}'; grp text[] := '{}'; act text[] := '{}'; chap text[] := '{}';
 dur integer[] := '{}'; tst integer[] := '{}'; rev boolean[] := '{}'; done boolean[] := '{}';
 used_a boolean[]; used_t boolean[]; total integer := 0; mins integer; tests integer := 0; g text; found_hit boolean;
 targets constant jsonb := '{"bio":23,"phys":17,"math":20,"chem":20,"general":15}';
 not_counted constant text[] := array['exam','simulation_exam','external_simulation_exam','exam_analysis','exam_troubleshooting','makeup'];
 entry jsonb; extra jsonb; ok_a boolean; ok_b boolean;
begin
 if target_week_start < date '2026-12-26' then return; end if;
 select p.study_field::text, p.grade into field, grade from public.profiles p where p.id = target_student_id;
 if grade is distinct from 12 or field is distinct from 'experimental_sciences' then return; end if;
 n := coalesce(jsonb_array_length(snapshot->'items'), 0);
 for i in 0..n-1 loop
  entry := snapshot->'items'->i; extra := snapshot->'extras'->'items'->i;
  dys := dys || (entry->>'dayOfWeek')::integer; subj := subj || btrim(entry->>'subject');
  grp := grp || private.planner_rule_group(entry->>'subject'); act := act || (entry->>'activityType');
  chap := chap || btrim(coalesce(entry->>'chapter','')); dur := dur || (entry->>'durationMinutes')::integer;
  tst := tst || case when jsonb_typeof(entry->'targetTestCount') = 'number' then (entry->>'targetTestCount')::integer else 0 end;
  rev := rev || (jsonb_typeof(extra->'review') = 'object' and (coalesce(extra->'review'->'reading','false'::jsonb) = 'true'::jsonb or coalesce(extra->'review'->'practice','false'::jsonb) = 'true'::jsonb));
  done := done || exists (select 1 from public.weekly_plan_item_completions c
   where c.student_id = target_student_id and c.item_id::text in (coalesce(entry->>'id',''), coalesce(entry->>'sourceItemId','')));
 end loop;
 -- Snapshot order is day order; keep it (the editor sorts the same way).
 -- 1. shares
 for i in 1..n loop if not (act[i] = any(not_counted)) then total := total + dur[i]; end if; end loop;
 for g in select jsonb_object_keys(targets) loop
  mins := 0;
  for i in 1..n loop if not (act[i] = any(not_counted)) and grp[i] is not distinct from g then mins := mins + dur[i]; end if; end loop;
  if total = 0 or mins * 100.0 / total < (targets->>g)::numeric - 5 - 1e-9 or mins * 100.0 / total > (targets->>g)::numeric + 5 + 1e-9 then
   raise exception 'Plan rules not met: share %', g using errcode = '22023'; end if;
 end loop;
 -- 2. weekly tests
 for i in 1..n loop if act[i] = 'practice_tests' then tests := tests + tst[i]; end if; end loop;
 if tests < 150 then raise exception 'Plan rules not met: tests' using errcode = '22023'; end if;
 -- 3. offline class on one day
 for i in 1..n loop for j in 1..n loop
  if act[i] = 'offline_class' and act[j] = 'offline_class' and subj[i] = subj[j] and chap[i] = chap[j] and dys[i] <> dys[j] then
   raise exception 'Plan rules not met: offline split' using errcode = '22023'; end if;
 end loop; end loop;
 for i in 1..n loop
  -- 4. lesson of a specialised subject -> tests the same day
  if act[i] = 'lesson' and grp[i] in ('bio','phys','chem','math') then
   found_hit := false;
   for j in 1..n loop if dys[j] = dys[i] and act[j] = 'practice_tests' and grp[j] = grp[i] then found_hit := true; end if; end loop;
   if not found_hit then raise exception 'Plan rules not met: lesson tests' using errcode = '22023'; end if;
  end if;
  -- 5. the day after an offline class
  if act[i] = 'offline_class' and grp[i] in ('bio','phys','chem','math') and dys[i] < 6 then
   ok_a := false; ok_b := false;
   for j in 1..n loop
    if dys[j] = dys[i] + 1 and grp[j] = grp[i] then
     if grp[i] = 'bio' then
      if act[j] = 'textbook_reading' and dur[j] between 30 and 60 then ok_a := true; end if;
      if act[j] = 'practice_tests' and dur[j] between 90 and 150 then ok_b := true; end if;
     else
      if act[j] = 'notes' then ok_a := true; end if;
      if act[j] = 'practice_tests' then ok_b := true; end if;
     end if;
    end if;
   end loop;
   if not (ok_a and ok_b) then raise exception 'Plan rules not met: after offline' using errcode = '22023'; end if;
  end if;
 end loop;
 -- 6. exams: analysis the same day; troubleshooting the same or next day (greedy, like the editor)
 used_a := array_fill(false, array[greatest(n,1)]); used_t := array_fill(false, array[greatest(n,1)]);
 for i in 1..n loop
  if act[i] <> 'exam' then continue; end if;
  k := null;
  for j in 1..n loop
   if k is null and dys[j] = dys[i] and act[j] = 'exam_analysis' and dur[j] >= 90 and not used_a[j]
    and (case when grp[i] is not null then grp[j] is not distinct from grp[i] else subj[j] = subj[i] end) then k := j; end if;
  end loop;
  if k is null then raise exception 'Plan rules not met: exam analysis' using errcode = '22023'; end if;
  used_a[k] := true; k := null;
  for j in 1..n loop
   if k is null and dys[j] = dys[i] and act[j] = 'exam_troubleshooting' and dur[j] >= 90 and not used_t[j]
    and (case when grp[i] is not null then grp[j] is not distinct from grp[i] else subj[j] = subj[i] end) then k := j; end if;
  end loop;
  if k is null and dys[i] < 6 then
   for j in 1..n loop
    if k is null and dys[j] = dys[i] + 1 and act[j] = 'exam_troubleshooting' and dur[j] >= 90 and not used_t[j]
     and (case when grp[i] is not null then grp[j] is not distinct from grp[i] else subj[j] = subj[i] end) then k := j; end if;
   end loop;
  end if;
  if k is null then raise exception 'Plan rules not met: exam troubleshooting' using errcode = '22023'; end if;
  used_t[k] := true;
 end loop;
 -- 7. simulation exam: four specialised analysis boxes on that day or later
 for i in 1..n loop
  if act[i] <> 'external_simulation_exam' then continue; end if;
  foreach g in array array['chem','phys','bio','math'] loop
   k := null;
   for j in 1..n loop
    if k is null and dys[j] >= dys[i] and act[j] = 'exam_analysis' and dur[j] >= 90 and not used_a[j] and grp[j] = g then k := j; end if;
   end loop;
   if k is null then raise exception 'Plan rules not met: simulation analysis' using errcode = '22023'; end if;
   used_a[k] := true;
  end loop;
 end loop;
 -- 8. general subjects carry the review tick
 for i in 1..n loop
  if grp[i] = 'general' and not done[i] and not (act[i] = 'offline_class' or act[i] = any(not_counted)) and not rev[i] then
   raise exception 'Plan rules not met: review' using errcode = '22023'; end if;
 end loop;
end; $function$;
revoke all on function private.planner_validate_plan_rules(uuid, date, jsonb) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.planner_publish_working_draft(target_student_id uuid, target_week_start date, expected_revision text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare d private.planner_working_drafts%rowtype;
begin
 perform private.require_planner_draft_access(target_student_id);
 if target_week_start is null or expected_revision is null or expected_revision !~ '^[1-9][0-9]{0,18}$' then raise exception 'Invalid draft' using errcode='22023'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended((select auth.uid())::text || ':' || target_student_id::text || ':' || target_week_start::text,73418));
 select * into d from private.planner_working_drafts where counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update;
 if not found or d.revision::text<>expected_revision then raise exception 'Draft has changed' using errcode='40001'; end if;
 if d.plan_id is not null then perform 1 from public.weekly_plans where id=d.plan_id and counselor_id=(select auth.uid()) and student_id=target_student_id and week_start=target_week_start for update; end if;
 if not pg_catalog.pg_try_advisory_xact_lock(pg_catalog.hashtextextended(target_student_id::text,73033)) then raise exception 'Student plan is busy; retry publication' using errcode='40001'; end if;
 perform 1 from public.counselor_students where counselor_id=(select auth.uid()) and student_id=target_student_id for update;
 if not found then raise exception 'Student not available' using errcode='42501'; end if;
 perform private.require_planner_draft_access(target_student_id);
 perform private.planner_validate_publication(target_student_id,d.plan_id,target_week_start,d.snapshot);
 perform private.planner_validate_plan_rules(target_student_id,target_week_start,d.snapshot);
 return private.planner_publish_working_draft_unvalidated(target_student_id,target_week_start,expected_revision);
end; $function$;

notify pgrst, 'reload schema';
