-- The registered files can be inspected only by content managers and super admins.
create function public.biology_staff_preview_path(target_note uuid, target_kind text) returns text
language plpgsql stable security definer set search_path='' as $$
declare result text;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role
    and not ((select private.current_user_role())='admin'::public.app_role and (select private.is_super_admin())) then
  raise exception 'Forbidden' using errcode='42501';
 end if;
 if target_kind not in ('cover','pdf') or target_kind is null then raise exception 'Invalid file';end if;
 select case when target_kind='cover' then cover_path else pdf_path end into result
 from private.biology_notes where id=target_note;
 if result is null then raise exception 'File unavailable';end if;
 return result;
end;$$;
revoke all on function public.biology_staff_preview_path(uuid,text) from public,anon;
grant execute on function public.biology_staff_preview_path(uuid,text) to authenticated;

create function private.biology_super_admin_asset(bucket text,path text) returns boolean
language sql stable security definer set search_path='' as $$
 select (select private.current_user_role())='admin'::public.app_role and (select private.is_super_admin())
 and exists(select 1 from private.biology_notes n where
  (bucket='biology-notes-pdf' and n.pdf_path=path) or (bucket='biology-notes-covers' and n.cover_path=path));
$$;
revoke all on function private.biology_super_admin_asset(text,text) from public,anon;
grant execute on function private.biology_super_admin_asset(text,text) to authenticated;
create policy biology_super_admin_preview on storage.objects for select to authenticated using (
 bucket_id in ('biology-notes-pdf','biology-notes-covers') and (select private.biology_super_admin_asset(bucket_id,name))
);
notify pgrst,'reload schema';
