-- Base Task Management Schema
-- Migration: Create foundation task management tables

-- ========================================
-- PART 1: CREATE TASK CATEGORIES TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL UNIQUE,
    description TEXT,
    color VARCHAR(50) DEFAULT '#3B82F6',
    icon VARCHAR(50) DEFAULT 'list.bullet',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 2: CREATE TASKS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title VARCHAR(255) NOT NULL,
    description TEXT,
    category_id UUID REFERENCES api.task_categories(id) ON DELETE SET NULL,
    project_id UUID REFERENCES api.projects(id) ON DELETE SET NULL,
    priority VARCHAR(50) DEFAULT 'medium', -- low, medium, high, urgent
    status VARCHAR(50) DEFAULT 'not_started', -- not_started, in_progress, completed, on_hold, cancelled
    assigned_to UUID REFERENCES api.users(id) ON DELETE SET NULL,
    created_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    due_date TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    estimated_hours DECIMAL(5,2),
    actual_hours DECIMAL(5,2),
    location VARCHAR(255),
    safety_requirements TEXT,
    materials_needed TEXT,
    dependencies TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true
);

-- ========================================
-- PART 3: CREATE TASK UPDATES TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_updates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    updated_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    update_type VARCHAR(50) NOT NULL, -- comment, status_change, assignment, progress, photo, completion
    content TEXT,
    old_value TEXT,
    new_value TEXT,
    photo_url VARCHAR(500),
    hours_logged DECIMAL(5,2),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 4: CREATE TASK ATTACHMENTS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_attachments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    file_name VARCHAR(255) NOT NULL,
    file_path VARCHAR(500) NOT NULL,
    file_size BIGINT NOT NULL,
    file_type VARCHAR(50) NOT NULL,
    uploaded_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 5: CREATE TASK CHECKLIST ITEMS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_checklist_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    item_text TEXT NOT NULL,
    is_completed BOOLEAN DEFAULT false,
    completed_by UUID REFERENCES api.users(id) ON DELETE SET NULL,
    completed_at TIMESTAMP WITH TIME ZONE,
    sort_order INTEGER DEFAULT 0
);

-- ========================================
-- PART 6: CREATE TASKS DETAILED VIEW
-- ========================================

CREATE OR REPLACE VIEW api.tasks_detailed AS
SELECT 
    t.*,
    tc.name as category_name,
    tc.color as category_color,
    tc.icon as category_icon,
    p.name as project_name,
    CONCAT(u1.first_name, ' ', u1.last_name) as assigned_full_name,
    CONCAT(u2.first_name, ' ', u2.last_name) as creator_full_name
FROM api.tasks t
LEFT JOIN api.task_categories tc ON t.category_id = tc.id
LEFT JOIN api.projects p ON t.project_id = p.id
LEFT JOIN api.users u1 ON t.assigned_to = u1.id
LEFT JOIN api.users u2 ON t.created_by = u2.id;

-- ========================================
-- PART 7: CREATE INDEXES FOR PERFORMANCE
-- ========================================

-- Task indexes
CREATE INDEX IF NOT EXISTS idx_tasks_category_id ON api.tasks(category_id);
CREATE INDEX IF NOT EXISTS idx_tasks_project_id ON api.tasks(project_id);
CREATE INDEX IF NOT EXISTS idx_tasks_assigned_to ON api.tasks(assigned_to);
CREATE INDEX IF NOT EXISTS idx_tasks_created_by ON api.tasks(created_by);
CREATE INDEX IF NOT EXISTS idx_tasks_status ON api.tasks(status);
CREATE INDEX IF NOT EXISTS idx_tasks_priority ON api.tasks(priority);
CREATE INDEX IF NOT EXISTS idx_tasks_due_date ON api.tasks(due_date);
CREATE INDEX IF NOT EXISTS idx_tasks_created_at ON api.tasks(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_tasks_is_active ON api.tasks(is_active);

-- Task updates indexes
CREATE INDEX IF NOT EXISTS idx_task_updates_task_id ON api.task_updates(task_id);
CREATE INDEX IF NOT EXISTS idx_task_updates_updated_by ON api.task_updates(updated_by);
CREATE INDEX IF NOT EXISTS idx_task_updates_created_at ON api.task_updates(created_at DESC);

-- Task attachments indexes
CREATE INDEX IF NOT EXISTS idx_task_attachments_task_id ON api.task_attachments(task_id);
CREATE INDEX IF NOT EXISTS idx_task_attachments_uploaded_by ON api.task_attachments(uploaded_by);

-- Task checklist items indexes
CREATE INDEX IF NOT EXISTS idx_task_checklist_items_task_id ON api.task_checklist_items(task_id);
CREATE INDEX IF NOT EXISTS idx_task_checklist_items_sort_order ON api.task_checklist_items(sort_order);

-- Task categories indexes
CREATE INDEX IF NOT EXISTS idx_task_categories_is_active ON api.task_categories(is_active);

-- ========================================
-- PART 8: CREATE STORAGE BUCKET FOR TASK FILES
-- ========================================

-- Create storage bucket for task attachments
INSERT INTO storage.buckets (id, name, public) 
VALUES ('task-attachments', 'task-attachments', false)
ON CONFLICT (id) DO NOTHING;

-- ========================================
-- PART 9: STORAGE POLICIES FOR TASK ATTACHMENTS
-- ========================================

-- Allow authenticated users to upload task attachments
CREATE POLICY "Authenticated users can upload task attachments" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'task-attachments');

-- Allow authenticated users to view task attachments
CREATE POLICY "Authenticated users can view task attachments" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'task-attachments');

-- Allow authenticated users to update task attachments
CREATE POLICY "Authenticated users can update task attachments" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'task-attachments');

-- Allow authenticated users to delete task attachments
CREATE POLICY "Authenticated users can delete task attachments" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'task-attachments');

-- ========================================
-- PART 10: GRANT PERMISSIONS
-- ========================================

-- Grant all permissions to roles
GRANT ALL ON TABLE api.task_categories TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.tasks TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_updates TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_attachments TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_checklist_items TO authenticated, anon, service_role;
GRANT SELECT ON api.tasks_detailed TO authenticated, anon, service_role;

-- Grant sequence permissions
GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO authenticated, anon, service_role;

-- ========================================
-- PART 11: DISABLE RLS FOR SIMPLICITY
-- ========================================

ALTER TABLE api.task_categories DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.tasks DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_updates DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_attachments DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_checklist_items DISABLE ROW LEVEL SECURITY;

-- ========================================
-- PART 12: CREATE TRIGGERS FOR UPDATED_AT
-- ========================================

CREATE TRIGGER update_task_categories_updated_at
    BEFORE UPDATE ON api.task_categories
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tasks_updated_at
    BEFORE UPDATE ON api.tasks
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ========================================
-- PART 13: INSERT SAMPLE TASK CATEGORIES
-- ========================================

INSERT INTO api.task_categories (name, description, color, icon) VALUES
('Foundation', 'Foundation and concrete work', '#8B5CF6', 'building.2'),
('Framing', 'Structural framing and carpentry', '#F59E0B', 'hammer'),
('Electrical', 'Electrical systems and wiring', '#EF4444', 'bolt'),
('Plumbing', 'Plumbing and water systems', '#3B82F6', 'drop'),
('HVAC', 'Heating, ventilation, and air conditioning', '#10B981', 'wind'),
('Roofing', 'Roofing and weatherproofing', '#6B7280', 'house'),
('Insulation', 'Insulation and thermal barriers', '#F97316', 'shield'),
('Drywall', 'Drywall installation and finishing', '#84CC16', 'rectangle'),
('Flooring', 'Floor installation and finishing', '#8B5CF6', 'square'),
('Exterior', 'Exterior work and landscaping', '#059669', 'tree'),
('Safety', 'Safety inspections and compliance', '#DC2626', 'exclamationmark.triangle'),
('Quality Control', 'Quality inspections and testing', '#7C3AED', 'checkmark.seal'),
('Documentation', 'Project documentation and reporting', '#6366F1', 'doc'),
('Client Communication', 'Client meetings and updates', '#EC4899', 'person.2'),
('Material Management', 'Material ordering and delivery', '#F59E0B', 'shippingbox')
ON CONFLICT (name) DO NOTHING;

-- Success notification
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'BASE TASK MANAGEMENT SCHEMA CREATED SUCCESSFULLY';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Task categories table created with sample data';
    RAISE NOTICE '✅ Tasks table created with comprehensive fields';
    RAISE NOTICE '✅ Task updates table created for activity tracking';
    RAISE NOTICE '✅ Task attachments table created';
    RAISE NOTICE '✅ Task checklist items table created';
    RAISE NOTICE '✅ Tasks detailed view created';
    RAISE NOTICE '✅ Storage bucket "task-attachments" configured';
    RAISE NOTICE '✅ All permissions granted';
    RAISE NOTICE '✅ Base task management ready for enhancements';
    RAISE NOTICE '==========================================';
END $$; 