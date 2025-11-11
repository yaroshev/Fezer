-- Break recursive RLS between chats and chat_participants via SECURITY DEFINER helpers

-- Helper: check chat participation (bypasses RLS via definer role)
create or replace function api.is_chat_participant(_chat_id uuid)
returns boolean
language sql
security definer
set search_path = api, public
as $$
  select exists (
    select 1
    from api.chat_participants cp
    where cp.chat_id = _chat_id
      and cp.user_id = auth.uid()
  );
$$;

-- Helper: check chat creator authority
create or replace function api.is_chat_creator(_chat_id uuid)
returns boolean
language sql
security definer
set search_path = api, public
as $$
  select exists (
    select 1
    from api.chats c
    where c.id = _chat_id
      and c.created_by = auth.uid()
  );
$$;

grant execute on function api.is_chat_participant(uuid) to authenticated;
grant execute on function api.is_chat_creator(uuid) to authenticated;

-- Recreate chats policies using helpers
drop policy if exists chats_select on api.chats;
create policy chats_select on api.chats
  for select using (
    api.is_chat_creator(id) or api.is_chat_participant(id)
  );

drop policy if exists chats_insert on api.chats;
create policy chats_insert on api.chats
  for insert with check (created_by = auth.uid());

drop policy if exists chats_update on api.chats;
create policy chats_update on api.chats
  for update using (api.is_chat_participant(id))
  with check (api.is_chat_participant(id));

drop policy if exists chats_delete on api.chats;
create policy chats_delete on api.chats
  for delete using (api.is_chat_creator(id));

-- Recreate chat_participants policies without self-reference
drop policy if exists chat_participants_select on api.chat_participants;
create policy chat_participants_select on api.chat_participants
  for select using (
    user_id = auth.uid() or api.is_chat_creator(chat_id)
  );

drop policy if exists chat_participants_insert on api.chat_participants;
create policy chat_participants_insert on api.chat_participants
  for insert with check (api.is_chat_creator(chat_id));

drop policy if exists chat_participants_delete on api.chat_participants;
create policy chat_participants_delete on api.chat_participants
  for delete using (api.is_chat_creator(chat_id));

-- Recreate chat_messages policies using helper
drop policy if exists chat_messages_select on api.chat_messages;
create policy chat_messages_select on api.chat_messages
  for select using (api.is_chat_participant(chat_id));

drop policy if exists chat_messages_insert on api.chat_messages;
create policy chat_messages_insert on api.chat_messages
  for insert with check (api.is_chat_participant(chat_id));


