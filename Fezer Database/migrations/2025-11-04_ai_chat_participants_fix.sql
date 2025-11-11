-- Fix recursive RLS on api.chat_participants by avoiding self-references

-- Drop old policies that referenced api.chat_participants inside itself
drop policy if exists chat_participants_select on api.chat_participants;
drop policy if exists chat_participants_insert on api.chat_participants;
drop policy if exists chat_participants_delete on api.chat_participants;

-- New policies:
-- Select: members can read their own row; chat creator can read all members
create policy chat_participants_select on api.chat_participants
  for select using (
    user_id = auth.uid()
    or exists (
      select 1 from api.chats c
      where c.id = chat_participants.chat_id
        and c.created_by = auth.uid()
    )
  );

-- Insert: only chat creator may add/remove participants (owner authority derived from chats.created_by)
create policy chat_participants_insert on api.chat_participants
  for insert with check (
    exists (
      select 1 from api.chats c
      where c.id = chat_participants.chat_id
        and c.created_by = auth.uid()
    )
  );

-- Delete: only chat creator may remove members
create policy chat_participants_delete on api.chat_participants
  for delete using (
    exists (
      select 1 from api.chats c
      where c.id = chat_participants.chat_id
        and c.created_by = auth.uid()
    )
  );


