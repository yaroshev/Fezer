-- Optional: call push-on-notification from Postgres (no Dashboard Webhook UI).
-- 1. Enable extension: Dashboard → Database → Extensions → pg_net
-- 2. Replace YOUR_PROJECT_REF and YOUR_WEBHOOK_SECRET (same as Edge secret WEBHOOK_SECRET)
-- 3. Run in SQL Editor

create extension if not exists pg_net with schema extensions;

create or replace function api.notify_push_on_notification()
returns trigger
language plpgsql
security definer
set search_path = api, pg_temp
as $$
declare
  payload jsonb;
begin
  payload := jsonb_build_object(
    'type', 'INSERT',
    'table', 'notifications',
    'schema', 'api',
    'record', to_jsonb(NEW),
    'old_record', null
  );

  perform net.http_post(
    url := 'https://YOUR_PROJECT_REF.supabase.co/functions/v1/push-on-notification',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer YOUR_WEBHOOK_SECRET'
    ),
    body := payload,
    timeout_milliseconds := 8000
  );

  return NEW;
end;
$$;

drop trigger if exists tr_notify_push_on_notification on api.notifications;

create trigger tr_notify_push_on_notification
after insert on api.notifications
for each row
execute function api.notify_push_on_notification();
