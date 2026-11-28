-- Biology notes store. All monetary amounts and discount slots are authoritative
-- server-side. No student service, counselor assignment or registration is changed.
create table private.biology_notes (
 id uuid primary key default gen_random_uuid(),
 title text not null check(char_length(btrim(title)) between 2 and 160),
 grade smallint not null check(grade in (10,11,12)),
 cover_path text, pdf_path text,
 price bigint check(price between 1000 and 1000000000),
 published boolean not null default false,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table private.biology_discount_gate(singleton boolean primary key default true check(singleton));
insert into private.biology_discount_gate values(true);
create table private.biology_orders (
 id uuid primary key default gen_random_uuid(), student_id uuid references public.profiles(id) on delete set null,
 note_id uuid not null references private.biology_notes(id), title text not null,
 base_price bigint not null check(base_price>=0), discount_percent smallint not null check(discount_percent in (0,40)), payable bigint not null check(payable>=0),
 status text not null check(status in ('reserved','pending','approved','rejected','expired')),
 expires_at timestamptz not null, receipt_path text unique, receipt_name text,
 rejection_reason text, created_at timestamptz not null default now(), reviewed_at timestamptz, reviewed_by uuid references public.profiles(id) on delete set null,
 check((status='reserved' and receipt_path is null) or status='expired' or (status in ('pending','approved','rejected') and receipt_path is not null))
);
create unique index biology_one_active_order on private.biology_orders(student_id) where status in ('reserved','pending');
create unique index biology_one_entitlement on private.biology_orders(student_id,note_id) where status='approved';
create index biology_order_status on private.biology_orders(status,created_at);
alter table private.biology_notes enable row level security;
alter table private.biology_orders enable row level security;
alter table private.biology_discount_gate enable row level security;
revoke all on private.biology_notes,private.biology_orders,private.biology_discount_gate from public,anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('biology-notes-pdf','biology-notes-pdf',false,52428800,array['application/pdf']),('biology-notes-covers','biology-notes-covers',true,5242880,array['image/jpeg','image/png','image/webp']) on conflict (id) do nothing;

create function private.biology_student_ok() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.profiles p join auth.users u on u.id=p.id where p.id=(select auth.uid()) and p.role='student'
  and (u.email_confirmed_at is not null or u.phone_confirmed_at is not null)
  and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id));
$$;
create function private.biology_can_read_pdf(path text) returns boolean language sql stable security definer set search_path='' as $$
 select (select private.current_user_role())='content_manager'::public.app_role or
 ((select private.biology_student_ok()) and exists(select 1 from private.biology_orders o join private.biology_notes n on n.id=o.note_id
  where o.student_id=(select auth.uid()) and o.status='approved' and n.pdf_path=path));
$$;
revoke all on function private.biology_student_ok(),private.biology_can_read_pdf(text) from public,anon;
grant execute on function private.biology_student_ok(),private.biology_can_read_pdf(text) to authenticated;
create policy biology_manager_upload on storage.objects for insert to authenticated with check (
 bucket_id in ('biology-notes-pdf','biology-notes-covers') and (select private.current_user_role())='content_manager'::public.app_role
 and (storage.foldername(name))[1]=(select auth.uid())::text
);
create function private.biology_asset_unused(bucket text,path text) returns boolean language sql stable security definer set search_path='' as $$
 select not exists(select 1 from private.biology_notes where (bucket='biology-notes-covers' and cover_path=path) or (bucket='biology-notes-pdf' and pdf_path=path));
$$;
revoke all on function private.biology_asset_unused(text,text) from public,anon;
grant execute on function private.biology_asset_unused(text,text) to authenticated;
create policy biology_manager_delete_unused on storage.objects for delete to authenticated using (
 bucket_id in ('biology-notes-pdf','biology-notes-covers') and (select private.current_user_role())='content_manager'::public.app_role
 and (storage.foldername(name))[1]=(select auth.uid())::text and (select private.biology_asset_unused(bucket_id,name))
);
create policy biology_pdf_read on storage.objects for select to authenticated using (bucket_id='biology-notes-pdf' and (select private.biology_can_read_pdf(name)));
create policy biology_cover_read on storage.objects for select to authenticated using (bucket_id='biology-notes-covers' and (select private.current_user_role())='content_manager'::public.app_role);
create function private.biology_receipt_may_upload() returns boolean language sql stable security definer set search_path='' as $$
 select (select private.biology_student_ok()) and exists(select 1 from private.biology_orders o where o.student_id=(select auth.uid()) and o.status='reserved' and o.expires_at>now());
$$;
revoke all on function private.biology_receipt_may_upload() from public,anon;
grant execute on function private.biology_receipt_may_upload() to authenticated;
create policy biology_receipt_upload on storage.objects for insert to authenticated with check (
 bucket_id='registration-receipts' and (storage.foldername(name))[1]=(select auth.uid())::text and (storage.foldername(name))[2]='biology-notes' and (select private.biology_receipt_may_upload())
);
-- This helper is security definer because storage policies run as the caller.
create function private.biology_receipt_unused(path text) returns boolean language sql stable security definer set search_path='' as $$
 select not exists(select 1 from private.biology_orders o where o.receipt_path=path);
$$;
revoke all on function private.biology_receipt_unused(text) from public,anon;
grant execute on function private.biology_receipt_unused(text) to authenticated;
create policy biology_receipt_protect on storage.objects as restrictive for delete to authenticated using (bucket_id<>'registration-receipts' or (select private.biology_receipt_unused(name)));

create function public.biology_public_catalog() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('remaining',greatest(0,50-(select count(*) from private.biology_orders o where o.discount_percent=40 and (o.status='approved' or (o.student_id is not null and (o.status='pending' or (o.status='reserved' and o.expires_at>now())))))),
 'items',coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'title',n.title,'grade',n.grade,'price',n.price,'cover_path',n.cover_path) order by n.created_at,n.id) from private.biology_notes n where n.published and n.price is not null and n.pdf_path is not null),'[]'::jsonb));
$$;
revoke all on function public.biology_public_catalog() from public;
grant execute on function public.biology_public_catalog() to anon,authenticated;

create function public.biology_manage_list() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role and not (select private.is_super_admin()) then raise exception 'Forbidden' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'title',title,'grade',grade,'cover_path',cover_path,'has_pdf',pdf_path is not null,'price',price,'published',published) order by created_at desc) from private.biology_notes),'[]'::jsonb);
end;$$;
create function public.biology_save_content(target_id uuid,target_title text,target_grade smallint,target_cover text,target_pdf text,target_published boolean) returns uuid language plpgsql security definer set search_path='' as $$
declare me uuid:=(select auth.uid()); result uuid; oldrow private.biology_notes%rowtype;
begin
 if (select private.current_user_role()) is distinct from 'content_manager'::public.app_role then raise exception 'Content manager only' using errcode='42501';end if;
 if length(btrim(coalesce(target_title,''))) not between 2 and 160 or target_grade not in (10,11,12) or target_published is null then raise exception 'Invalid content';end if;
 if target_id is not null then select * into oldrow from private.biology_notes where id=target_id for update; if not found then raise exception 'Note unavailable';end if;end if;
 target_cover:=coalesce(target_cover,oldrow.cover_path); target_pdf:=coalesce(target_pdf,oldrow.pdf_path);
 if target_cover is not null and target_cover is distinct from oldrow.cover_path and (split_part(target_cover,'/',1)<>me::text or not exists(select 1 from storage.objects where bucket_id='biology-notes-covers' and name=target_cover)) then raise exception 'Cover unavailable';end if;
 if target_pdf is not null and target_pdf is distinct from oldrow.pdf_path and (split_part(target_pdf,'/',1)<>me::text or not exists(select 1 from storage.objects where bucket_id='biology-notes-pdf' and name=target_pdf)) then raise exception 'PDF unavailable';end if;
 if target_id is null then insert into private.biology_notes(title,grade,cover_path,pdf_path,published) values(btrim(target_title),target_grade,target_cover,target_pdf,target_published) returning id into result;
 else update private.biology_notes set title=btrim(target_title),grade=target_grade,cover_path=target_cover,pdf_path=target_pdf,published=target_published,updated_at=now() where id=target_id returning id into result;end if;
 return result;
end;$$;
create function public.biology_set_price(target_id uuid,target_price bigint) returns void language plpgsql security definer set search_path='' as $$
begin
 if not (select private.is_super_admin()) then raise exception 'Super admin only' using errcode='42501';end if;
 if target_price is null or target_price not between 1000 and 1000000000 then raise exception 'Invalid price';end if;
 update private.biology_notes set price=target_price,updated_at=now() where id=target_id;
 if not found then raise exception 'Note unavailable';end if;
end;$$;
revoke all on function public.biology_manage_list(),public.biology_save_content(uuid,text,smallint,text,text,boolean),public.biology_set_price(uuid,bigint) from public,anon;
grant execute on function public.biology_manage_list(),public.biology_save_content(uuid,text,smallint,text,text,boolean),public.biology_set_price(uuid,bigint) to authenticated;

create function public.biology_reserve(target_note uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=(select auth.uid()); n private.biology_notes%rowtype; existing private.biology_orders%rowtype; slots bigint; discount smallint:=0; oid uuid; expiry timestamptz:=now()+interval '30 minutes';
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 update private.biology_orders set status='expired' where status='reserved' and expires_at<=now();
 select * into existing from private.biology_orders where student_id=me and status in ('reserved','pending') for update;
 if found then return jsonb_build_object('status','existing','order_id',existing.id);end if;
 select * into n from private.biology_notes where id=target_note and published and price is not null and pdf_path is not null;
 if not found then raise exception 'Note unavailable';end if;
 if exists(select 1 from private.biology_orders where student_id=me and note_id=target_note and status='approved') then raise exception 'Already owned';end if;
 select count(*) into slots from private.biology_orders where discount_percent=40 and (status='approved' or (student_id is not null and (status='pending' or (status='reserved' and expires_at>now()))));
 -- One discounted purchase per student, even when they purchase other notes later.
 if slots<50 and not exists(select 1 from private.biology_orders where student_id=me and discount_percent=40 and status='approved') then discount:=40;end if;
 insert into private.biology_orders(student_id,note_id,title,base_price,discount_percent,payable,status,expires_at)
 values(me,n.id,n.title,n.price,discount,(n.price*(100-discount)+50)/100,'reserved',expiry) returning id into oid;
 return jsonb_build_object('status','ok','order_id',oid,'expires_at',expiry);
end;$$;
create function public.biology_submit_receipt(target_order uuid,target_receipt text,target_name text) returns void language plpgsql security definer set search_path='' as $$
declare me uuid:=(select auth.uid()); o private.biology_orders%rowtype;
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 select * into o from private.biology_orders where id=target_order and student_id=me for update;
 if not found or o.status<>'reserved' or o.expires_at<=now() then raise exception 'Reservation expired';end if;
 if split_part(coalesce(target_receipt,''),'/',1)<>me::text or split_part(coalesce(target_receipt,''),'/',2)<>'biology-notes' or length(coalesce(target_name,'')) not between 1 and 150 then raise exception 'Invalid receipt';end if;
 perform 1 from storage.objects where bucket_id='registration-receipts' and name=target_receipt for key share;
 if not found then raise exception 'Receipt unavailable';end if;
 update private.biology_orders set status='pending',receipt_path=target_receipt,receipt_name=target_name where id=o.id;
end;$$;
create function public.biology_student_orders() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'note_id',o.note_id,'title',o.title,'base_price',o.base_price,'discount_percent',o.discount_percent,'payable',o.payable,'status',case when o.status='reserved' and o.expires_at<=now() then 'expired' else o.status end,'expires_at',o.expires_at,'rejection_reason',o.rejection_reason) order by o.created_at desc) from private.biology_orders o where o.student_id=(select auth.uid())),'[]'::jsonb);
end;$$;
create function public.biology_admin_orders() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',o.id,'student_name',p.full_name,'phone',p.phone,'title',o.title,'base_price',o.base_price,'discount_percent',o.discount_percent,'payable',o.payable,'created_at',o.created_at) order by o.created_at) from private.biology_orders o join public.profiles p on p.id=o.student_id where o.status='pending' and p.role='student' and not exists(select 1 from private.student_account_blocks b where b.student_id=p.id)),'[]'::jsonb);
end;$$;
create function public.biology_admin_review(target_order uuid,decision text,reason text) returns void language plpgsql security definer set search_path='' as $$
begin
 if (select private.current_user_role()) is distinct from 'admin'::public.app_role then raise exception 'Admin only' using errcode='42501';end if;
 if decision not in ('approved','rejected') or (decision='rejected' and length(btrim(coalesce(reason,''))) not between 5 and 500) then raise exception 'Invalid decision';end if;
 perform 1 from private.biology_discount_gate where singleton for update;
 update private.biology_orders set status=decision,rejection_reason=case when decision='rejected' then btrim(reason) else null end,reviewed_at=now(),reviewed_by=(select auth.uid()) where id=target_order and status='pending' and exists(select 1 from public.profiles p where p.id=student_id and p.role='student') and not exists(select 1 from private.student_account_blocks b where b.student_id=biology_orders.student_id);
 if not found then raise exception 'Order unavailable' using errcode='40001';end if;
end;$$;
create function public.biology_order_receipt(target_order uuid) returns text language plpgsql stable security definer set search_path='' as $$
declare result text;
begin
 select receipt_path into result from private.biology_orders where id=target_order and (student_id=(select auth.uid()) or (select private.current_user_role())='admin'::public.app_role);
 if result is null then raise exception 'Receipt unavailable' using errcode='42501';end if;return result;
end;$$;
create function public.biology_owned_pdf(target_note uuid) returns text language plpgsql stable security definer set search_path='' as $$
declare result text;
begin
 if not (select private.biology_student_ok()) then raise exception 'Student account required' using errcode='42501';end if;
 select n.pdf_path into result from private.biology_notes n join private.biology_orders o on o.note_id=n.id where n.id=target_note and o.student_id=(select auth.uid()) and o.status='approved';
 if result is null then raise exception 'PDF unavailable' using errcode='42501';end if;return result;
end;$$;
revoke all on function public.biology_reserve(uuid),public.biology_submit_receipt(uuid,text,text),public.biology_student_orders(),public.biology_admin_orders(),public.biology_admin_review(uuid,text,text),public.biology_order_receipt(uuid),public.biology_owned_pdf(uuid) from public,anon;
grant execute on function public.biology_reserve(uuid),public.biology_submit_receipt(uuid,text,text),public.biology_student_orders(),public.biology_admin_orders(),public.biology_admin_review(uuid,text,text),public.biology_order_receipt(uuid),public.biology_owned_pdf(uuid) to authenticated;
notify pgrst,'reload schema';
