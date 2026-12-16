-- Rollback 271: stop the job and drop the helper. Plans already created stay (never delete production data).
select cron.unschedule(jobid) from cron.job where jobname = 'nova-auto-weekly-plans';
drop function if exists private.auto_weekly_plans_run();
drop table if exists private.auto_plan_students;
