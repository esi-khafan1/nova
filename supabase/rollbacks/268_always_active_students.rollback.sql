-- Rollback 268: removes the lock only.
drop trigger if exists guard_always_active_student on public.profiles;
drop function if exists private.guard_always_active_student();
drop table if exists private.always_active_students;
