-- Team and Team Members RLS adjustments
-- Goals:
-- 1) Allow any authenticated user to create a team
-- 2) Automatically allow the creator to insert themselves as leader in api.team_members
-- 3) Permit leaders (and developers) to manage memberships

-- Helper: assume api.is_developer() already exists

-- Ensure RLS is enabled (idempotent)
alter table if exists api.teams enable row level security;
alter table if exists api.team_members enable row level security;

-- Teams policies
drop policy if exists teams_select on api.teams;
create policy teams_select on api.teams
  for select using (true);

drop policy if exists teams_insert on api.teams;
create policy teams_insert on api.teams
  for insert with check (created_by = auth.uid() or api.is_developer());

drop policy if exists teams_update on api.teams;
create policy teams_update on api.teams
  for update using (api.is_developer() or created_by = auth.uid()) with check (api.is_developer() or created_by = auth.uid());

drop policy if exists teams_delete on api.teams;
create policy teams_delete on api.teams
  for delete using (api.is_developer() or created_by = auth.uid());

-- Team members policies
drop policy if exists team_members_select on api.team_members;
create policy team_members_select on api.team_members
  for select using (true);

drop policy if exists team_members_insert on api.team_members;
create policy team_members_insert on api.team_members
  for insert with check (
    -- creator can insert themselves; developers can insert anyone
    user_id = auth.uid()
    or api.is_developer()
    or exists (
      select 1 from api.teams t
      where t.id = team_id
        and (t.created_by = auth.uid() or api.is_developer())
    )
  );

drop policy if exists team_members_update on api.team_members;
create policy team_members_update on api.team_members
  for update using (
    api.is_developer() or
    exists (
      select 1 from api.team_members tm2
      where tm2.team_id = team_members.team_id
        and tm2.user_id = auth.uid()
        and tm2.role = 'leader'
    )
  ) with check (true);

drop policy if exists team_members_delete on api.team_members;
create policy team_members_delete on api.team_members
  for delete using (
    api.is_developer() or
    user_id = auth.uid() or
    exists (
      select 1 from api.team_members tm2
      where tm2.team_id = team_members.team_id
        and tm2.user_id = auth.uid()
        and tm2.role = 'leader'
    )
  );


