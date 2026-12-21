-- 273: exam PDFs for counselors before the exam (owner + Yas, 2026-12-21).
--
-- Students ask for the question booklet PDF before their exam so they can
-- print it. The counselor now gets it from /dashboard/counselor/exam-pdfs
-- instead of a chain of messages.
--
-- Only the question PDF (pdf_url) is returned: never explanation_pdf_url,
-- key_answers or subject_ranges. Only for a student assigned to the calling
-- counselor, only published booklet exams that student can take, only exams
-- the student has not submitted, and only when the student's own window
-- (counselor extension, then the planner exam box, then the exam itself)
-- starts within the next 7 days or is open right now.

create or replace function public.counselor_student_exam_pdfs(target_student_id uuid)
returns table(
  exam_id uuid, title text, starts_at timestamptz, ends_at timestamptz,
  booklet_id uuid, booklet_title text, question_count integer,
  sort_order integer, pdf_url text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select private.current_user_role()) is distinct from 'counselor'::public.app_role
     or not exists (
       select 1 from public.counselor_students cs
       where cs.student_id = target_student_id and cs.counselor_id = (select auth.uid())
     )
  then raise exception 'Student not assigned' using errcode = '42501'; end if;

  return query
  with win as (
    select exam.id, exam.title,
      coalesce(ext.starts_at, box.starts_at, exam.starts_at) as w_start,
      coalesce(ext.ends_at, box.ends_at, exam.start_window_ends_at,
               exam.starts_at + make_interval(mins => exam.duration_minutes::integer)) as w_end
    from public.exams exam
    left join lateral private.box_exam_window(exam.id, target_student_id) box on true
    left join public.exam_extensions ext
      on ext.exam_id = exam.id and ext.student_id = target_student_id
    where exam.status = 'published' and exam.mode = 'booklet'
      and private.student_can_access_exam(exam.id, target_student_id)
      and not exists (
        select 1 from public.exam_attempts a
        where a.exam_id = exam.id and a.student_id = target_student_id
          and a.submitted_at is not null
      )
  )
  select win.id, win.title, win.w_start, win.w_end,
         b.id, b.title, b.question_count::integer, b.sort_order::integer, b.pdf_url
  from win
  join public.exam_booklets b on b.exam_id = win.id
  where win.w_start <= now() + interval '7 days'
    and win.w_end > now()
    and nullif(btrim(b.pdf_url), '') is not null
  order by win.w_start, win.id, b.sort_order
  limit 200;
end $$;

revoke all on function public.counselor_student_exam_pdfs(uuid) from public, anon;
grant execute on function public.counselor_student_exam_pdfs(uuid) to authenticated;
