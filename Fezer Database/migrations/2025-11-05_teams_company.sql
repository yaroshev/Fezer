-- Add company_id to api.teams and related helpers (idempotent)
-- A team optionally belongs to a company

-- Ensure table exists before altering
do $$ begin
  perform 1 from information_schema.tables where table_schema = 'api' and table_name = 'teams';
  if not found then
    raise notice 'api.teams does not exist; skipping company_id addition';
    return;
  end if;
end $$;

-- Add column if missing
do $$ begin
  if not exists (
    select 1
    from information_schema.columns
    where table_schema = 'api' and table_name = 'teams' and column_name = 'company_id'
  ) then
    alter table api.teams
      add column company_id uuid null references api.companies(id) on delete set null;
  end if;
end $$;

-- Create index (if not exists) for faster lookups by company
do $$ begin
  if not exists (
    select 1 from pg_indexes where schemaname = 'api' and indexname = 'idx_teams_company_id'
  ) then
    create index idx_teams_company_id on api.teams(company_id);
  end if;
end $$;

-- Grant basic access to anon/authenticated (RLS still applies)
grant select, insert, update on table api.teams to anon;
grant select, insert, update on table api.teams to authenticated;

-- No RLS change needed; existing teams_update policy already restricts updates to creator/developer






