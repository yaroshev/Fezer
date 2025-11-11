-- api.chats: chat threads for AI and human participants
create table if not exists api.chats (
    id uuid primary key default gen_random_uuid(),
    title text,
    created_by uuid not null references api.users(id) on delete restrict,
    is_archived boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

alter table api.chats enable row level security;

-- api.chat_participants: membership of users in a chat
create table if not exists api.chat_participants (
    id uuid primary key default gen_random_uuid(),
    chat_id uuid not null references api.chats(id) on delete cascade,
    user_id uuid not null references api.users(id) on delete cascade,
    role text not null default 'member', -- owner | member
    joined_at timestamptz not null default now(),
    unique (chat_id, user_id)
);

alter table api.chat_participants enable row level security;

-- api.chat_messages: messages within chats
create table if not exists api.chat_messages (
    id uuid primary key default gen_random_uuid(),
    chat_id uuid not null references api.chats(id) on delete cascade,
    sender_id uuid references api.users(id) on delete set null,
    sender_type text not null check (sender_type in ('user','assistant','system','tool')),
    content text not null,
    metadata jsonb not null default '{}'::jsonb,
    created_at timestamptz not null default now()
);

alter table api.chat_messages enable row level security;

-- Maintain updated_at on chats
drop trigger if exists trg_chats_updated_at on api.chats;
create trigger trg_chats_updated_at
before update on api.chats
for each row execute function api.set_updated_at();

-- Helper dropped: avoid recursive policy calls through functions

-- RLS for chats: participants only
drop policy if exists chats_select on api.chats;
create policy chats_select on api.chats
  for select using (
    -- Allow: creator OR participant
    created_by = auth.uid() or exists (
      select 1 from api.chat_participants p
      where p.chat_id = id and p.user_id = auth.uid()
    )
  );

drop policy if exists chats_insert on api.chats;
create policy chats_insert on api.chats
  for insert with check (
    created_by = auth.uid()
  );

drop policy if exists chats_update on api.chats;
create policy chats_update on api.chats
  for update using (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = id and p.user_id = auth.uid()
    )
  ) with check (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = id and p.user_id = auth.uid()
    )
  );

drop policy if exists chats_delete on api.chats;
create policy chats_delete on api.chats
  for delete using (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = id and p.user_id = auth.uid() and lower(p.role) = 'owner'
    )
  );

-- RLS for chat_participants: only members can see members; only owner can add/remove
drop policy if exists chat_participants_select on api.chat_participants;
create policy chat_participants_select on api.chat_participants
  for select using (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = chat_id and p.user_id = auth.uid()
    )
  );

drop policy if exists chat_participants_insert on api.chat_participants;
create policy chat_participants_insert on api.chat_participants
  for insert with check (
    -- allow owners to add; OR allow chat creator to add initial participant
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = chat_id and p.user_id = auth.uid() and lower(p.role) = 'owner'
    )
    or exists (
      select 1 from api.chats c
      where c.id = chat_id and c.created_by = auth.uid()
    )
  );

drop policy if exists chat_participants_delete on api.chat_participants;
create policy chat_participants_delete on api.chat_participants
  for delete using (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = chat_id and p.user_id = auth.uid() and lower(p.role) = 'owner'
    )
  );

-- RLS for chat_messages: visible to participants; inserts allowed for participants
drop policy if exists chat_messages_select on api.chat_messages;
create policy chat_messages_select on api.chat_messages
  for select using (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = chat_id and p.user_id = auth.uid()
    )
  );

drop policy if exists chat_messages_insert on api.chat_messages;
create policy chat_messages_insert on api.chat_messages
  for insert with check (
    exists (
      select 1 from api.chat_participants p
      where p.chat_id = chat_id and p.user_id = auth.uid()
    )
  );

-- Indexes for performance
create index if not exists idx_chats_created_at on api.chats(created_at desc);
create index if not exists idx_chat_participants_chat on api.chat_participants(chat_id);
create index if not exists idx_chat_participants_user on api.chat_participants(user_id);
create index if not exists idx_chat_messages_chat_time on api.chat_messages(chat_id, created_at desc);

-- Convenience view for listing chats with last message
create or replace view api.chats_with_last_message as
select 
  c.*, 
  lm.content as last_message_content,
  lm.created_at as last_message_at
from api.chats c
left join lateral (
  select m.content, m.created_at
  from api.chat_messages m
  where m.chat_id = c.id
  order by m.created_at desc
  limit 1
) lm on true;

-- Realtime: add tables to supabase publication (views are not realtime)
do $$ begin
  execute 'alter publication supabase_realtime add table api.chats';
exception when duplicate_object then null; end $$;
do $$ begin
  execute 'alter publication supabase_realtime add table api.chat_messages';
exception when duplicate_object then null; end $$;

-- (tenant_id removed) no tenant constraint required


