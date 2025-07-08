-- TOOL MANAGEMENT SCHEMA MIGRATION

-- 1. Create schema
CREATE SCHEMA IF NOT EXISTS tool_management;

-- 2. Tool status enum
CREATE TYPE tool_management.tool_status AS ENUM ('available', 'checked-out', 'maintenance', 'lost');

-- 3. Tools table
CREATE TABLE tool_management.tools (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL,
    qr_code TEXT,
    status tool_management.tool_status NOT NULL DEFAULT 'available',
    assigned_to UUID REFERENCES user_management.users(id),
    category TEXT,
    purchase_price DOUBLE PRECISION,
    serial_number TEXT,
    project_id UUID REFERENCES project_management.projects(id),
    created_at TIMESTAMPTZ DEFAULT now()
);

-- 4. Tool log (checkout/assignment history)
CREATE TYPE tool_management.tool_action AS ENUM ('check_out', 'check_in', 'transfer', 'maintenance', 'lost', 'found', 'created', 'updated');

CREATE TABLE tool_management.tool_log (
    id UUID PRIMARY KEY,
    tool_id UUID NOT NULL REFERENCES tool_management.tools(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES user_management.users(id),
    action tool_management.tool_action NOT NULL,
    notes TEXT,
    location TEXT,
    timestamp TIMESTAMPTZ DEFAULT now(),
    project_id UUID REFERENCES project_management.projects(id)
);

-- 5. Tool categories (optional, for filtering)
CREATE TABLE tool_management.tool_categories (
    id UUID PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    description TEXT
);

-- 6. Tool-category assignment (many-to-many, optional)
CREATE TABLE tool_management.tool_category_assignments (
    tool_id UUID NOT NULL REFERENCES tool_management.tools(id) ON DELETE CASCADE,
    category_id UUID NOT NULL REFERENCES tool_management.tool_categories(id) ON DELETE CASCADE,
    PRIMARY KEY (tool_id, category_id)
);

-- 7. Indexes for performance
CREATE INDEX idx_tools_status ON tool_management.tools(status);
CREATE INDEX idx_tools_project_id ON tool_management.tools(project_id);
CREATE INDEX idx_tool_log_tool_id ON tool_management.tool_log(tool_id);
CREATE INDEX idx_tool_log_user_id ON tool_management.tool_log(user_id); 