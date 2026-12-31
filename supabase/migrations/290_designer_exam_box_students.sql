-- Exam designers see each exam box's student grade and study field
-- (Sahar 2026-12-31). Read-only helper beside designer_exam_box_notes();
-- designer_exam_boxes() keeps its signature. Role check comes from
-- designer_exam_boxes(), which raises for non-designers.
create or replace function public.designer_exam_box_students()
returns table(item_id uuid, grade smallint, study_field text)
language sql
stable security definer
set search_path to ''
as $function$
 select b.item_id, pr.grade, pr.study_field::text
 from public.designer_exam_boxes() b
 join public.profiles pr on pr.id=b.student_id;
$function$;

revoke all on function public.designer_exam_box_students() from public, anon;
grant execute on function public.designer_exam_box_students() to authenticated;
