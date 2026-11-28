-- Treat a missing role as unauthorized, including for stale super-admin records.
create or replace function public.biology_staff_preview_path(target_note uuid, target_kind text) returns text
language plpgsql stable security definer set search_path='' as $$
declare result text;
begin
 if ((select private.current_user_role())='content_manager'::public.app_role) is not true
    and ((select private.current_user_role())='admin'::public.app_role and (select private.is_super_admin())) is not true then
  raise exception 'Forbidden' using errcode='42501';
 end if;
 if target_kind not in ('cover','pdf') or target_kind is null then raise exception 'Invalid file';end if;
 select case when target_kind='cover' then cover_path else pdf_path end into result
 from private.biology_notes where id=target_note;
 if result is null then raise exception 'File unavailable';end if;
 return result;
end;$$;
notify pgrst,'reload schema';
