-- Rollback of 294: timer and wake time for active students only (definition before 294).
create or replace function private.require_active_student()
 returns uuid
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare me uuid := (select auth.uid());
begin
  if me is null or (select private.current_user_role()) is distinct from 'student'::public.app_role
     or not exists (select 1 from public.profiles p where p.id = me and p.registration_status = 'active') then
    raise exception 'Only active students can use the study timer' using errcode = '42501';
  end if;
  return me;
end; $function$;
