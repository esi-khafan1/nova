-- 295: retire the public renewal discount code (owner, 2027-01-01).
-- Support now applies renewal discounts by hand. Any code typed into
-- quote_student_renewal is rejected as invalid while the secret is inactive.
-- Nothing is deleted: the secret row, attempts and past quotes stay as they are.
alter table private.renewal_discount_secret add column if not exists active boolean not null default true;
update private.renewal_discount_secret set active = false;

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
   if not found or not secret.active or pg_catalog.sha256(secret.salt||pg_catalog.convert_to(pg_catalog.upper(pg_catalog.btrim(target_code)),'UTF8')) is distinct from secret.digest then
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
