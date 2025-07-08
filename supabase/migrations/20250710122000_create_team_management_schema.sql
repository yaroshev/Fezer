-- TEAM MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS team_management;

-- 2. Team role enum
CREATE TYPE team_management.team_role AS ENUM ('leader', 'member');

-- 3. Teams table
CREATE TABLE team_management.teams (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT now(),
    created_by UUID NOT NULL REFERENCES user_management.users(id),
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Team members table
CREATE TABLE team_management.team_members (
    id UUID PRIMARY KEY,
    team_id UUID NOT NULL REFERENCES team_management.teams(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    role team_management.team_role NOT NULL DEFAULT 'member',
    joined_at TIMESTAMPTZ DEFAULT now()
);

-- 5. Project team assignments (cross-linking teams to projects)
CREATE TABLE team_management.project_team_assignments (
    id UUID PRIMARY KEY,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    team_id UUID NOT NULL REFERENCES team_management.teams(id) ON DELETE CASCADE,
    assigned_at TIMESTAMPTZ DEFAULT now(),
    assigned_by UUID REFERENCES user_management.users(id)
);

-- 6. Indexes for performance
CREATE INDEX idx_team_members_team_id ON team_management.team_members(team_id);
CREATE INDEX idx_team_members_user_id ON team_management.team_members(user_id);
CREATE INDEX idx_project_team_assignments_project_id ON team_management.project_team_assignments(project_id);
CREATE INDEX idx_project_team_assignments_team_id ON team_management.project_team_assignments(team_id); 