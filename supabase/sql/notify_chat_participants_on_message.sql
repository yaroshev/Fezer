-- Run once in Supabase SQL Editor (schema api).
-- When a user sends a chat message, inserts api.notifications for every other participant.
-- Your webhook on api.notifications → hyper-responder → push.

create or replace function api.notify_chat_message_participants()
returns trigger
language plpgsql
security definer
set search_path = api, pg_temp
as $$
declare
  p record;
  v_title text;
  v_preview text;
begin
  -- Only human messages with a sender (skip assistant/system noise)
  if new.sender_type is distinct from 'user' or new.sender_id is null then
    return new;
  end if;

  select c.title into v_title from api.chats c where c.id = new.chat_id limit 1;
  v_preview := left(new.content, 180);

  for p in
    select cp.user_id
    from api.chat_participants cp
    where cp.chat_id = new.chat_id
      and cp.user_id is distinct from new.sender_id
  loop
    insert into api.notifications (
      id,
      user_id,
      title,
      message,
      type,
      related_id,
      is_read,
      created_at
    )
    values (
      gen_random_uuid(),
      p.user_id,
      coalesce(nullif(trim(v_title), ''), 'New message'),
      v_preview,
      'chat_message',
      new.chat_id::text,
      false,
      now()
    );
  end loop;

  return new;
end;
$$;

drop trigger if exists tr_notify_chat_participants_on_message on api.chat_messages;

create trigger tr_notify_chat_participants_on_message
  after insert on api.chat_messages
  for each row
  execute function api.notify_chat_message_participants();
