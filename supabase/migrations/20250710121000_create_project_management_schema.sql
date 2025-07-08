-- PROJECT MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS project_management;

-- 2. Projects table
CREATE TABLE project_management.projects (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    location TEXT,
    assigned_manager_id UUID REFERENCES user_management.users(id),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ
);

-- 3. Project phases table
CREATE TABLE project_management.project_phases (
    id UUID PRIMARY KEY,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    start_date DATE,
    end_date DATE,
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ
);

-- 4. Project drawings table
CREATE TABLE project_management.project_drawings (
    id UUID PRIMARY KEY,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    file_path TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_size BIGINT,
    file_type TEXT NOT NULL,
    uploaded_by UUID REFERENCES user_management.users(id),
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now(),
    is_active BOOLEAN DEFAULT TRUE
);

-- 5. Project team assignments table
CREATE TABLE project_management.project_team_assignments (
    id UUID PRIMARY KEY,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES user_management.users(id) ON DELETE CASCADE,
    role TEXT,
    assigned_at TIMESTAMPTZ DEFAULT now()
);

-- 6. Project stats table (optional, for future use)
CREATE TABLE project_management.project_stats (
    id UUID PRIMARY KEY,
    project_id UUID NOT NULL REFERENCES project_management.projects(id) ON DELETE CASCADE,
    stat_key TEXT NOT NULL,
    stat_value TEXT,
    recorded_at TIMESTAMPTZ DEFAULT now()
);

-- 7. Indexes for performance
CREATE INDEX idx_projects_manager_id ON project_management.projects(assigned_manager_id);
CREATE INDEX idx_project_phases_project_id ON project_management.project_phases(project_id);
CREATE INDEX idx_project_drawings_project_id ON project_management.project_drawings(project_id);
CREATE INDEX idx_project_team_assignments_project_id ON project_management.project_team_assignments(project_id);
CREATE INDEX idx_project_team_assignments_user_id ON project_management.project_team_assignments(user_id); 