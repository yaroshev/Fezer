-- Grants for AI chat objects so PostgREST can access them via `authenticated`

-- Schema access
grant usage on schema api to authenticated;

-- Table privileges (RLS still applies)
grant select, insert, update, delete on table api.chats to authenticated;
grant select, insert, update, delete on table api.chat_participants to authenticated;
grant select, insert, update, delete on table api.chat_messages to authenticated;

-- View privileges
grant select on table api.chats_with_last_message to authenticated;

-- Make future objects in schema api accessible to `authenticated`
alter default privileges for role postgres in schema api
  grant select, insert, update, delete on tables to authenticated;
alter default privileges for role postgres in schema api
  grant usage, select on sequences to authenticated;


