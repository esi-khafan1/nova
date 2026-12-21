-- Rollback for 273: removes the counselor exam PDF list. No data is touched.
drop function if exists public.counselor_student_exam_pdfs(uuid);
