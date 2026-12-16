-- 266: Renewal pricing per admin price list (2026-12-16).
-- * Fixed discounted monthly renewal price (with the 15% renewal code) per grade/plan,
--   instead of an exact 15% of the list price. Multi-month = monthly x months. Code still required.
-- * Premium (progress) list price for grades 9-11: 3,400,000 -> 3,300,000 (new registration too).
-- No data is deleted. Existing quotes/requests keep their already-quoted prices.
-- Rollback: supabase/rollbacks/266_renewal_fixed_discount_prices.rollback.sql

alter table private.course_offer_settings
  add column if not exists renewal_discount_price integer,
  add constraint course_offer_settings_renewal_discount_price_check
    check (renewal_discount_price is null or (renewal_discount_price between 0 and 100000000 and renewal_discount_price % 10000 = 0));

update private.course_offer_settings set monthly_price=3300000 where grade in (9,10,11) and plan='progress';
update private.course_offer_settings set renewal_discount_price=2490000 where grade in (9,10,11) and plan='base';
update private.course_offer_settings set renewal_discount_price=2790000 where grade in (9,10,11) and plan='progress';
update private.course_offer_settings set renewal_discount_price=2700000 where grade=12 and plan='base';
update private.course_offer_settings set renewal_discount_price=3000000 where grade=12 and plan='progress';

CREATE OR REPLACE FUNCTION public.quote_student_renewal(target_grade smallint, target_field text, target_course text, target_months smallint, target_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=(select auth.uid()); monthly bigint; renewal_monthly bigint; original bigint; final bigint; discount smallint:=0; attempt private.renewal_discount_attempts%rowtype; qid uuid; secret private.renewal_discount_secret%rowtype;
begin
 perform private.require_renewal_access();
 if target_grade is null or target_grade not between 9 and 12 or target_course is null or target_course not in ('base','progress') or target_months is null or target_months not in (1,3,6,12)
 or (target_grade=9 and target_field is not null) or (target_grade<>9 and (target_field is null or target_field not in ('mathematics','experimental_sciences','humanities')))
 or length(coalesce(target_code,''))>64 then raise exception 'Invalid selection' using errcode='22023'; end if;
 if not (select public.course_enrollment_open()) then raise exception 'Course capacity full' using errcode='P0001';end if;
 select monthly_price,renewal_discount_price into monthly,renewal_monthly from private.course_offer_settings where grade=target_grade and plan=target_course;
 if monthly is null then raise exception 'Offer unavailable' using errcode='22023';end if;
 if btrim(coalesce(target_code,''))<>'' then
   insert into private.renewal_discount_attempts(student_id) values(me) on conflict(student_id) do nothing;
   select * into attempt from private.renewal_discount_attempts where student_id=me for update;
   if attempt.window_start < now()-interval '15 minutes' then update private.renewal_discount_attempts set attempts=0,window_start=now() where student_id=me returning * into attempt;end if;
   if attempt.attempts>=8 then return jsonb_build_object('status','limited');end if;
   update private.renewal_discount_attempts set attempts=attempts+1 where student_id=me;
   select * into secret from private.renewal_discount_secret where singleton;
   if not found or pg_catalog.sha256(secret.salt||pg_catalog.convert_to(pg_catalog.upper(pg_catalog.btrim(target_code)),'UTF8')) is distinct from secret.digest then
    return jsonb_build_object('status','invalid');
   end if;
   discount:=15;
 end if;
 original:=monthly*target_months;
 if discount=15 and renewal_monthly is not null then final:=renewal_monthly*target_months; else final:=(original*(100-discount)+50)/100; end if;
 insert into private.renewal_quotes(student_id,grade,study_field,course_type,months,base_price,discount_percent,payable_price)
 values(me,target_grade,target_field,target_course,target_months,original,discount,final) returning id into qid;
 return jsonb_build_object('status','ok','quote_id',qid,'base_price',original,'discount_percent',discount,'payable_price',final);
end;$function$;
