-- api.companies
create table if not exists api.companies (
    id uuid primary key default gen_random_uuid(),
    name text not null unique,
    slug text generated always as (replace(lower(name), ' ', '-')) stored,
    is_active boolean not null default true,
    created_by uuid not null references api.users(id) on delete restrict,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

alter table api.companies enable row level security;

-- api.company_members: many-to-many mapping users <-> companies
create table if not exists api.company_members (
    id uuid primary key default gen_random_uuid(),
    company_id uuid not null references api.companies(id) on delete cascade,
    user_id uuid not null references api.users(id) on delete cascade,
    role text default 'member',
    joined_at timestamptz not null default now(),
    unique (company_id, user_id)
);

alter table api.company_members enable row level security;

-- Ensure API roles can access the schema and base tables (policies still enforce RLS)
grant usage on schema api to anon;
grant usage on schema api to authenticated;
grant usage on schema api to service_role;

grant select, insert, update, delete on table api.companies to anon;
grant select, insert, update, delete on table api.companies to authenticated;
grant select, insert, update, delete on table api.company_members to anon;
grant select, insert, update, delete on table api.company_members to authenticated;

-- simple view for member counts
create or replace view api.company_with_counts as
select c.*, coalesce(count(m.id), 0) as member_count
from api.companies c
left join api.company_members m on m.company_id = c.id
group by c.id;

-- Expose view to API roles (views don't use RLS; must grant explicitly)
grant select on api.company_with_counts to anon;
grant select on api.company_with_counts to authenticated;
grant select on api.company_with_counts to service_role;

-- triggers to keep updated_at fresh
create or replace function api.set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

drop trigger if exists trg_companies_updated_at on api.companies;
create trigger trg_companies_updated_at
before update on api.companies
for each row execute function api.set_updated_at();

-- RLS Policies
-- Auth note: treat users with role = 'developer' as admins
-- Helper predicate
create or replace function api.is_developer() returns boolean language sql as $$
  select exists (
    select 1 from api.users u where u.id = auth.uid() and lower(u.role) = 'developer'
  );
$$;

-- Companies policies
drop policy if exists companies_select on api.companies;
create policy companies_select on api.companies
  for select using (true);

drop policy if exists companies_insert on api.companies;
create policy companies_insert on api.companies
  for insert with check (created_by = auth.uid() or api.is_developer());

drop policy if exists companies_update on api.companies;
create policy companies_update on api.companies
  for update using (api.is_developer() or created_by = auth.uid()) with check (api.is_developer() or created_by = auth.uid());

drop policy if exists companies_delete on api.companies;
create policy companies_delete on api.companies
  for delete using (api.is_developer() or created_by = auth.uid());

-- Company members policies
drop policy if exists company_members_select on api.company_members;
create policy company_members_select on api.company_members
  for select using (true);

drop policy if exists company_members_insert on api.company_members;
create policy company_members_insert on api.company_members
  for insert with check (
    api.is_developer() or user_id = auth.uid() or
    exists (
      select 1 from api.companies c where c.id = company_id and (c.created_by = auth.uid() or api.is_developer())
    )
  );

drop policy if exists company_members_update on api.company_members;
create policy company_members_update on api.company_members
  for update using (
    api.is_developer() or user_id = auth.uid() or
    exists (
      select 1 from api.companies c where c.id = company_id and (c.created_by = auth.uid() or api.is_developer())
    )
  ) with check (true);

drop policy if exists company_members_delete on api.company_members;
create policy company_members_delete on api.company_members
  for delete using (
    api.is_developer() or user_id = auth.uid() or
    exists (
      select 1 from api.companies c where c.id = company_id and (c.created_by = auth.uid() or api.is_developer())
    )
  );

-- Automatically add creator as company owner
create or replace function api.add_company_creator_membership()
returns trigger as $$
begin
  insert into api.company_members (id, company_id, user_id, role)
  values (gen_random_uuid(), new.id, new.created_by, 'owner')
  on conflict do nothing;
  return new;
end;
$$ language plpgsql;

drop trigger if exists trg_companies_add_owner on api.companies;
create trigger trg_companies_add_owner
after insert on api.companies
for each row execute function api.add_company_creator_membership();


