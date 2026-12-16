-- 268: students the owner keeps always active (test/owner accounts).
-- A listed student can never leave registration_status = 'active'
-- (admin_disable_student and any other update are blocked). Rows are added by the owner via SQL only.
create table if not exists private.always_active_students (
  student_id uuid primary key references public.profiles(id) on delete cascade,
  note text,
  created_at timestamptz not null default now()
);
alter table private.always_active_students enable row level security;
revoke all on private.always_active_students from public, anon, authenticated;

create or replace function private.guard_always_active_student()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.registration_status is distinct from 'active'
     and exists (select 1 from private.always_active_students a where a.student_id = old.id) then
    raise exception 'This student is locked as always active' using errcode = '42501';
  end if;
  return new;
end; $$;
revoke all on function private.guard_always_active_student() from public, anon, authenticated;

drop trigger if exists guard_always_active_student on public.profiles;
create trigger guard_always_active_student
  before update of registration_status on public.profiles
  for each row execute function private.guard_always_active_student();

insert into private.always_active_students(student_id, note)
values ('6bdd30c6-1e52-4fba-a496-5b6a5a88a7c0', 'Owner test account (doob0508), locked 2026-12-16')
on conflict (student_id) do nothing;
