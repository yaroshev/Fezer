-- Person-to-person connection request → api.notifications → webhook → push
--
-- Client inserts `api.event` with:
--   type = 'connection_request'
--   actor_id = sender (requester)
--   object_id = sender (same pattern as swap_request)
--   payload.recipient_user_id = UUID of user who should receive the notification
--   payload.status = 'pending'
--
-- Run in Supabase SQL Editor after deploying the iOS change that inserts this event.
--
-- If INSERT fails on missing `data` column:
--   alter table api.notifications add column if not exists data jsonb default '{}'::jsonb;

create or replace function api.notify_connection_request_from_event()
returns trigger
language plpgsql
security definer
set search_path = api, pg_temp
as $$
declare
  v_recipient uuid;
  v_sender uuid;
  v_label text;
  v_message text;
begin
  if new.type is distinct from 'connection_request' then
    return new;
  end if;

  v_recipient := nullif(trim(coalesce(new.payload->>'recipient_user_id', '')), '')::uuid;
  v_sender := new.actor_id;

  if v_recipient is null or v_sender is null then
    return new;
  end if;

  if v_recipient = v_sender then
    return new;
  end if;

  select coalesce(
    nullif(trim(concat_ws(' ', nullif(trim(u.first_name), ''), nullif(trim(u.last_name), ''))), ''),
    nullif(trim(u.email), ''),
    'Someone'
  )
  into v_label
  from api.users u
  where u.id = v_sender
  limit 1;

  v_message := coalesce(v_label, 'Someone') || ' wants to connect with you.';

  insert into api.notifications (
    id,
    user_id,
    title,
    message,
    type,
    related_id,
    is_read,
    created_at,
    data
  )
  values (
    gen_random_uuid(),
    v_recipient,
    'Connection request',
    v_message,
    'connection_request',
    new.id::text,
    false,
    now(),
    jsonb_build_object(
      'event_id', new.id::text,
      'from_user_id', v_sender::text,
      'recipient_user_id', v_recipient::text
    )
  );

  return new;
end;
$$;

drop trigger if exists tr_notify_connection_request on api.event;

create trigger tr_notify_connection_request
  after insert on api.event
  for each row
  execute function api.notify_connection_request_from_event();
