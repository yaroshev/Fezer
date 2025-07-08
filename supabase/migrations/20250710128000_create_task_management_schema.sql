-- TASK MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS task_management;

-- 2. Task priority and status enums
CREATE TYPE task_management.task_priority AS ENUM ('low', 'medium', 'high', 'urgent');
CREATE TYPE task_management.task_status AS ENUM ('upcoming', 'active', 'completed', 'on_hold', 'cancelled');
CREATE TYPE task_management.task_update_type AS ENUM ('comment', 'status_change', 'assignment', 'progress', 'photo', 'completion', 'issue');

-- 3. Task categories table
CREATE TABLE task_management.task_categories (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    color TEXT,
    icon TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ
);

-- 4. Tasks table
CREATE TABLE task_management.tasks (
    id UUID PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    category_id UUID REFERENCES task_management.task_categories(id),
    project_id UUID REFERENCES project_management.projects(id),
    priority task_management.task_priority NOT NULL DEFAULT 'medium',
    status task_management.task_status NOT NULL DEFAULT 'upcoming',
    assigned_to UUID REFERENCES user_management.users(id),
    created_by UUID NOT NULL REFERENCES user_management.users(id),
    due_date TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    estimated_hours DOUBLE PRECISION,
    actual_hours DOUBLE PRECISION,
    location TEXT,
    safety_requirements TEXT,
    materials_needed TEXT,
    dependencies TEXT,
    instructions TEXT,
    template_id UUID,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ,
    is_active BOOLEAN DEFAULT TRUE
);

-- 5. Task team assignments table
CREATE TABLE task_management.task_team_assignments (
    id UUID PRIMARY KEY,
    task_id UUID NOT NULL REFERENCES task_management.tasks(id) ON DELETE CASCADE,
    team_id UUID NOT NULL REFERENCES team_management.teams(id) ON DELETE CASCADE,
    assigned_at TIMESTAMPTZ DEFAULT now(),
    assigned_by UUID REFERENCES user_management.users(id)
);

-- 6. Task updates table
CREATE TABLE task_management.task_updates (
    id UUID PRIMARY KEY,
    task_id UUID NOT NULL REFERENCES task_management.tasks(id) ON DELETE CASCADE,
    updated_by UUID NOT NULL REFERENCES user_management.users(id),
    update_type task_management.task_update_type NOT NULL,
    content TEXT,
    old_value TEXT,
    new_value TEXT,
    photo_url TEXT,
    hours_logged DOUBLE PRECISION,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 7. Task attachments table
CREATE TABLE task_management.task_attachments (
    id UUID PRIMARY KEY,
    task_id UUID NOT NULL REFERENCES task_management.tasks(id) ON DELETE CASCADE,
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    file_type TEXT NOT NULL,
    file_size BIGINT,
    uploaded_by UUID REFERENCES user_management.users(id),
    description TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 8. Task checklist items table
CREATE TABLE task_management.task_checklist_items (
    id UUID PRIMARY KEY,
    task_id UUID NOT NULL REFERENCES task_management.tasks(id) ON DELETE CASCADE,
    item_text TEXT NOT NULL,
    is_completed BOOLEAN DEFAULT FALSE,
    completed_by UUID REFERENCES user_management.users(id),
    completed_at TIMESTAMPTZ,
    sort_order INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 9. Recurring tasks table (optional)
CREATE TABLE task_management.recurring_tasks (
    id UUID PRIMARY KEY,
    template_id UUID,
    next_run TIMESTAMPTZ,
    interval_days INT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 10. Indexes for performance
CREATE INDEX idx_tasks_project_id ON task_management.tasks(project_id);
CREATE INDEX idx_tasks_category_id ON task_management.tasks(category_id);
CREATE INDEX idx_task_team_assignments_task_id ON task_management.task_team_assignments(task_id);
CREATE INDEX idx_task_team_assignments_team_id ON task_management.task_team_assignments(team_id);
CREATE INDEX idx_task_updates_task_id ON task_management.task_updates(task_id);
CREATE INDEX idx_task_attachments_task_id ON task_management.task_attachments(task_id);
CREATE INDEX idx_task_checklist_items_task_id ON task_management.task_checklist_items(task_id); 