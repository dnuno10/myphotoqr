-- Daily job that sends anniversary emails (run once in the SQL editor,
-- after the memories_subscription migration and after deploying the
-- `memories-anniversary` Edge Function).
--
-- Replace <CRON_SECRET> with the same value you set as the CRON_SECRET
-- secret of the Edge Functions. Safe to run more than once.

-- Scheduler (pg_cron) and HTTP client (pg_net).
create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;

grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

select vault.create_secret('<CRON_SECRET>', 'memories_cron_secret')
where not exists (
  select 1 from vault.secrets where name = 'memories_cron_secret'
);

select cron.unschedule('memories-anniversary-daily')
where exists (select 1 from cron.job where jobname = 'memories-anniversary-daily');

-- Every day at 16:00 UTC (08:00 in Tijuana).
select cron.schedule(
  'memories-anniversary-daily',
  '0 16 * * *',
  $$
  select net.http_post(
    url := 'https://ozgycqyiizxzgltrimjf.supabase.co/functions/v1/memories-anniversary',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', (
        select decrypted_secret from vault.decrypted_secrets
        where name = 'memories_cron_secret'
      )
    ),
    body := '{}'::jsonb
  );
  $$
);
