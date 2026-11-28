// Synthetic PGlite only: no production data or credentials.
const {PGlite}=require('@electric-sql/pglite');const {randomUUID}=require('node:crypto');const fs=require('node:fs');const assert=require('node:assert/strict');
(async()=>{const db=new PGlite();try{
 await db.exec(`create role anon;create role authenticated;create schema auth;create schema private;create schema storage;
 create type public.app_role as enum('student','admin','content_manager');
 create table public.profiles(id uuid primary key,full_name text,phone text,role public.app_role,registration_status text);
 create table auth.users(id uuid primary key,email_confirmed_at timestamptz,phone_confirmed_at timestamptz);
 create table private.student_account_blocks(student_id uuid primary key);
 create table private.super_admins(user_id uuid primary key);
 create table storage.buckets(id text primary key,name text,public bool,file_size_limit bigint,allowed_mime_types text[]);
 create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text,unique(bucket_id,name));
 create function storage.foldername(text) returns text[] language sql immutable as $$select string_to_array($1,'/')$$;
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
 create function private.current_user_role() returns public.app_role language sql stable security definer as $$select role from public.profiles where id=auth.uid()$$;
 create function private.is_super_admin() returns boolean language sql stable security definer as $$select exists(select 1 from private.super_admins where user_id=auth.uid())$$;
 grant usage on schema auth,private,storage,public to anon,authenticated;grant select,insert,delete on storage.objects to authenticated;
 alter table storage.objects enable row level security;
 create policy own_read on storage.objects for select to authenticated using(bucket_id='registration-receipts' and (split_part(name,'/',1)=auth.uid()::text or private.current_user_role()='admin'));
 create policy own_remove on storage.objects for delete to authenticated using(bucket_id='registration-receipts' and split_part(name,'/',1)=auth.uid()::text);
 `);
 await db.exec(fs.readFileSync('supabase/migrations/260_biology_notes_store.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/261_biology_publish_after_pricing.sql','utf8'));
 const manager=randomUUID(),superadmin=randomUUID(),admin=randomUUID(),student=randomUUID(),other=randomUUID(),blocked=randomUUID(),unconfirmed=randomUUID();
 for(const [id,role] of [[manager,'content_manager'],[superadmin,'admin'],[admin,'admin'],[student,'student'],[other,'student'],[blocked,'student'],[unconfirmed,'student']]){await db.query('insert into public.profiles values($1,$2,null,$3,$4)',[id,'test',role,'incomplete']);await db.query('insert into auth.users values($1,now(),null)',[id]);}
 await db.query('insert into private.super_admins values($1)',[superadmin]);await db.query('insert into private.student_account_blocks values($1)',[blocked]);await db.query('update auth.users set email_confirmed_at=null where id=$1',[unconfirmed]);
 const actor=async id=>{await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[id??'']);await db.exec('set role authenticated')};
 const pdf=`${manager}/test.pdf`,cover=`${manager}/cover.png`;
 await actor(manager);await db.query('insert into storage.objects(bucket_id,name) values($1,$2),($3,$4)',['biology-notes-pdf',pdf,'biology-notes-covers',cover]);
 const note=(await db.query('select public.biology_save_content(null,$1,10::smallint,$2,$3,true) v',['test biology',cover,pdf])).rows[0].v;
 await assert.rejects(()=>db.query('select public.biology_set_price($1,100000)',[note]),/Super admin only/);
 assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.items.length,0);
 await db.query('select public.biology_save_content($1,$2,10::smallint,null,null,true)',[note,'test biology']);
 assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.items.length,0);
 await actor(admin);await assert.rejects(()=>db.query('select public.biology_set_price($1,100000)',[note]),/Super admin only/);
 await actor(student);await assert.rejects(()=>db.query('select public.biology_reserve($1)',[note]),/Note unavailable/);
 await actor(superadmin);await db.query('select public.biology_set_price($1,100000)',[note]);assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.items[0].price,100000);
 await actor(manager);await db.query('select public.biology_save_content($1,$2,10::smallint,null,null,false)',[note,'test biology']);assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.items.length,1);
 await actor(blocked);await assert.rejects(()=>db.query('select public.biology_reserve($1)',[note]),/Student account required/);
 await actor(unconfirmed);await assert.rejects(()=>db.query('select public.biology_reserve($1)',[note]),/Student account required/);
 await actor(student);await assert.rejects(()=>db.query('select public.biology_owned_pdf($1)',[note]),/PDF unavailable/);
 assert.equal((await db.query('select count(*)::int n from storage.objects where bucket_id=$1',['biology-notes-pdf'])).rows[0].n,0);
 const order=(await db.query('select public.biology_reserve($1) v',[note])).rows[0].v.order_id;
 assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.remaining,49);
 const own=(await db.query('select public.biology_student_orders() v')).rows[0].v[0];assert.equal(own.payable,60000);assert.equal(own.discount_percent,40);
 const receipt=`${student}/biology-notes/${randomUUID()}.jpg`;await db.query('insert into storage.objects(bucket_id,name) values($1,$2)',['registration-receipts',receipt]);
 await db.query('select public.biology_submit_receipt($1,$2,$3)',[order,receipt,'receipt.jpg']);
 assert.equal((await db.query('delete from storage.objects where name=$1 returning name',[receipt])).rows.length,0);
 await actor(other);await assert.rejects(()=>db.query('select public.biology_order_receipt($1)',[order]),/Receipt unavailable/);await assert.rejects(()=>db.query('select public.biology_owned_pdf($1)',[note]),/PDF unavailable/);
 await db.exec('reset role');await db.query('insert into private.student_account_blocks values($1)',[student]);await actor(admin);
 assert.equal((await db.query('select public.biology_admin_orders() v')).rows[0].v.length,0,'blocked students must not appear in admin service queue');
 await assert.rejects(()=>db.query("select public.biology_admin_review($1,'approved',null)",[order]),/Order unavailable/);
 await db.exec('reset role');await db.query('delete from private.student_account_blocks where student_id=$1',[student]);await actor(admin);
 assert.equal((await db.query('select public.biology_admin_orders() v')).rows[0].v.length,1);await db.query("select public.biology_admin_review($1,'approved',null)",[order]);await assert.rejects(()=>db.query("select public.biology_admin_review($1,'approved',null)",[order]),/Order unavailable/);
 await actor(student);assert.equal((await db.query('select public.biology_owned_pdf($1) v',[note])).rows[0].v,pdf);assert.equal((await db.query('select count(*)::int n from storage.objects where bucket_id=$1',['biology-notes-pdf'])).rows[0].n,1);
 await db.exec('reset role');assert.equal((await db.query('select registration_status from public.profiles where id=$1',[student])).rows[0].registration_status,'incomplete');
 await actor(other);const second=(await db.query('select public.biology_reserve($1) v',[note])).rows[0].v.order_id;const rec2=`${other}/biology-notes/${randomUUID()}.jpg`;await db.query('insert into storage.objects(bucket_id,name) values($1,$2)',['registration-receipts',rec2]);await db.query('select public.biology_submit_receipt($1,$2,$3)',[second,rec2,'r.jpg']);await actor(admin);await db.query("select public.biology_admin_review($1,'rejected','wrong amount')",[second]);assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.remaining,49);
 // Fill all remaining slots using synthetic approved purchases, then verify
 // authoritative full-price calculation and denial of direct table writes.
 await db.exec('reset role');
 let firstFixture;for(let i=0;i<48;i++){
  const id=randomUUID();if(!firstFixture)firstFixture=id;await db.query('insert into public.profiles values($1,$2,null,$3,$4)',[id,'fixture','student','active']);
  await db.query(`insert into private.biology_orders(student_id,note_id,title,base_price,discount_percent,payable,status,expires_at,receipt_path) values($1,$2,'fixture',100000,40,60000,'approved',now(),$3)`,[id,note,`${id}/fixture.jpg`]);
 }
 await actor(other);const last=(await db.query('select public.biology_reserve($1) v',[note])).rows[0].v.order_id;
 assert.equal((await db.query('select public.biology_student_orders() v')).rows[0].v.find(x=>x.id===last).discount_percent,40);
 assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.remaining,0);
 await db.exec('reset role');await db.query('delete from public.profiles where id=$1',[firstFixture]);assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.remaining,0,'deleted approved buyer still consumes historical slot');
 const third=randomUUID();await db.exec('reset role');await db.query('insert into public.profiles values($1,$2,null,$3,$4)',[third,'fixture','student','disabled']);await db.query('insert into auth.users values($1,now(),null)',[third]);
 await actor(third);const full=(await db.query('select public.biology_reserve($1) v',[note])).rows[0].v.order_id;
 const fullRow=(await db.query('select public.biology_student_orders() v')).rows[0].v.find(x=>x.id===full);assert.equal(fullRow.discount_percent,0);assert.equal(fullRow.payable,100000);
 await assert.rejects(()=>db.query('update private.biology_notes set price=1'),/permission denied/);await assert.rejects(()=>db.query("select public.biology_save_content(null,'fraud',10::smallint,null,null,true)"),/Content manager only/);
 await db.exec('reset role');await db.query("update private.biology_orders set expires_at=now()-interval '1 minute' where id=$1",[last]);
 assert.equal((await db.query('select public.biology_public_catalog() v')).rows[0].v.remaining,1);
 await actor(other);await assert.rejects(()=>db.query('select public.biology_submit_receipt($1,$2,$3)',[last,rec2,'r.jpg']),/Reservation expired/);
 console.log('PASS: role separation, confirmed/inactive/blocked accounts, capacity 50, expiry, pricing, secure receipts, rejection and PDF entitlements');
 }finally{await db.close()}})().catch(e=>{console.error(e);process.exitCode=1});
