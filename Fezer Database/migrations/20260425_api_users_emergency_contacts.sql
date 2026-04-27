-- Optional JSON array: [{ "name": "…", "phone": "…" }, …]
alter table if exists api.users
    add column if not exists emergency_contacts jsonb not null default '[]'::jsonb;

comment on column api.users.emergency_contacts is 'Named phone contacts for account owner; profile UI only.';
