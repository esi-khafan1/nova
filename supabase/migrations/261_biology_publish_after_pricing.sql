-- Pricing is the approval step. Content edits preserve the approval state.
-- Previously saved drafts become visible only
-- when a super admin explicitly sets their price; no existing rows are changed.
create or replace function public.biology_save_content(target_id uuid,target_title text,target_grade smallint,target_cover text,target_pdf text,target_published boolean) returns uuid language plpgsql security definer set search_path='' as $$
declare me uuid:=(select auth.uid()); result uuid; oldrow private.biology_notes%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501';end if;
 if length(btrim(coalesce(target_title,''))) not between 2 and 160 or target_grade not in (10,11,12) or target_published is null then raise exception 'Invalid content';end if;
 if target_id is not null then select * into oldrow from private.biology_notes where id=target_id for update; if not found then raise exception 'Note unavailable';end if;end if;
 target_cover:=coalesce(target_cover,oldrow.cover_path); target_pdf:=coalesce(target_pdf,oldrow.pdf_path);
 if target_cover is not null and target_cover is distinct from oldrow.cover_path and (split_part(target_cover,'/',1)<>me::text or not exists(select 1 from storage.objects where bucket_id='biology-notes-covers' and name=target_cover)) then raise exception 'Cover unavailable';end if;
 if target_pdf is not null and target_pdf is distinct from oldrow.pdf_path and (split_part(target_pdf,'/',1)<>me::text or not exists(select 1 from storage.objects where bucket_id='biology-notes-pdf' and name=target_pdf)) then raise exception 'PDF unavailable';end if;
 if target_id is null then insert into private.biology_notes(title,grade,cover_path,pdf_path,published) values(btrim(target_title),target_grade,target_cover,target_pdf,false) returning id into result;
 else update private.biology_notes set title=btrim(target_title),grade=target_grade,cover_path=target_cover,pdf_path=target_pdf,updated_at=now() where id=target_id returning id into result;end if;
 return result;
end;$$;

create or replace function public.biology_set_price(target_id uuid,target_price bigint) returns void language plpgsql security definer set search_path='' as $$
begin
 if not (select private.is_super_admin()) then raise exception 'Super admin only' using errcode='42501';end if;
 if target_price is null or target_price not between 1000 and 1000000000 then raise exception 'Invalid price';end if;
 update private.biology_notes set price=target_price,published=true,updated_at=now() where id=target_id;
 if not found then raise exception 'Note unavailable';end if;
end;$$;
notify pgrst,'reload schema';
