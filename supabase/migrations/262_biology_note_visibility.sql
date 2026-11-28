-- A super admin can take a note off sale without deleting its files or orders.
create function public.biology_set_visibility(target_id uuid, target_published boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not (select private.is_super_admin()) then raise exception 'Super admin only' using errcode='42501'; end if;
 if target_published is null then raise exception 'Invalid visibility'; end if;
 update private.biology_notes set published=target_published,updated_at=now()
 where id=target_id and (not target_published or (price is not null and pdf_path is not null));
 if not found then raise exception 'Note unavailable or missing price or PDF'; end if;
end;$$;
revoke all on function public.biology_set_visibility(uuid,boolean) from public,anon;
grant execute on function public.biology_set_visibility(uuid,boolean) to authenticated;

-- First pricing publishes, but changing an existing price must not unhide a
-- note that was deliberately removed from sale.
create or replace function public.biology_set_price(target_id uuid,target_price bigint) returns void language plpgsql security definer set search_path='' as $$
begin
 if not (select private.is_super_admin()) then raise exception 'Super admin only' using errcode='42501';end if;
 if target_price is null or target_price not between 1000 and 1000000000 then raise exception 'Invalid price';end if;
 update private.biology_notes set price=target_price,published=case when price is null then true else published end,updated_at=now() where id=target_id;
 if not found then raise exception 'Note unavailable';end if;
end;$$;
notify pgrst,'reload schema';
