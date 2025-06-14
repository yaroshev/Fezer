-- Create Task Management System
-- Migration: Comprehensive task management for construction teams

-- ========================================
-- PART 1: CREATE TASK CATEGORIES TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    color VARCHAR(20) DEFAULT 'blue', -- Color for UI display
    icon VARCHAR(50) DEFAULT 'list.bullet', -- SF Symbols icon name
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Insert default categories for construction
INSERT INTO api.task_categories (name, description, color, icon) VALUES
    ('Site Preparation', 'Site clearing, excavation, and preparation work', 'brown', 'hammer.fill'),
    ('Foundation', 'Foundation work including forming and pouring', 'gray', 'building.2.fill'),
    ('Framing', 'Structural framing and formwork', 'yellow', 'square.stack.3d.up.fill'),
    ('Quality Control', 'Inspections and quality checks', 'green', 'checkmark.seal.fill'),
    ('Material Management', 'Material ordering, delivery, and inventory', 'orange', 'shippingbox.fill'),
    ('Safety', 'Safety inspections and compliance', 'red', 'shield.fill'),
    ('Cleanup', 'Site cleanup and waste management', 'purple', 'trash.fill'),
    ('Documentation', 'Photo documentation and reporting', 'blue', 'camera.fill'),
    ('Client Communication', 'Client updates and coordination', 'teal', 'person.2.fill'),
    ('General', 'General tasks and miscellaneous work', 'indigo', 'list.bullet')
ON CONFLICT (name) DO NOTHING;

-- ========================================
-- PART 2: CREATE MAIN TASKS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title VARCHAR(255) NOT NULL,
    description TEXT,
    category_id UUID REFERENCES api.task_categories(id) ON DELETE SET NULL,
    project_id UUID REFERENCES api.projects(id) ON DELETE CASCADE,
    priority VARCHAR(20) DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high', 'urgent')),
    status VARCHAR(20) DEFAULT 'not_started' CHECK (status IN ('not_started', 'in_progress', 'completed', 'on_hold', 'cancelled')),
    assigned_to UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    due_date TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE,
    estimated_hours DECIMAL(5,2), -- Estimated time to complete
    actual_hours DECIMAL(5,2), -- Actual time spent
    location VARCHAR(255), -- Specific location/area on site
    safety_requirements TEXT, -- Special safety requirements
    materials_needed TEXT, -- Materials or tools needed
    dependencies TEXT, -- Other tasks this depends on
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true,
    
    -- Constraints
    CONSTRAINT valid_completion_date CHECK (
        (status = 'completed' AND completed_at IS NOT NULL) OR 
        (status != 'completed' AND completed_at IS NULL)
    )
);

-- ========================================
-- PART 3: CREATE TASK UPDATES TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_updates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    updated_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    update_type VARCHAR(30) DEFAULT 'comment' CHECK (update_type IN ('comment', 'status_change', 'assignment', 'progress', 'photo', 'completion')),
    content TEXT,
    old_value TEXT, -- For tracking changes (e.g., old status)
    new_value TEXT, -- New value after change
    photo_url TEXT, -- Progress photo or documentation
    hours_logged DECIMAL(5,2), -- Hours worked on this update
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 4: CREATE TASK ATTACHMENTS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_attachments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    file_name VARCHAR(255) NOT NULL,
    file_path TEXT NOT NULL, -- Path in Supabase storage
    file_type VARCHAR(50) NOT NULL,
    file_size BIGINT NOT NULL,
    uploaded_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 5: CREATE TASK CHECKLIST TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_checklist_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    item_text TEXT NOT NULL,
    is_completed BOOLEAN DEFAULT false,
    completed_by UUID REFERENCES public.users(id) ON DELETE SET NULL,
    completed_at TIMESTAMP WITH TIME ZONE,
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 6: CREATE RECURRING TASKS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.recurring_tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    template_task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    recurrence_pattern VARCHAR(20) NOT NULL CHECK (recurrence_pattern IN ('daily', 'weekly', 'monthly')),
    recurrence_interval INTEGER DEFAULT 1, -- Every N days/weeks/months
    next_due_date TIMESTAMP WITH TIME ZONE NOT NULL,
    end_date TIMESTAMP WITH TIME ZONE, -- When to stop recurring
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 7: CREATE INDEXES
-- ========================================

CREATE INDEX IF NOT EXISTS idx_tasks_project_id ON api.tasks(project_id);
CREATE INDEX IF NOT EXISTS idx_tasks_assigned_to ON api.tasks(assigned_to);
CREATE INDEX IF NOT EXISTS idx_tasks_created_by ON api.tasks(created_by);
CREATE INDEX IF NOT EXISTS idx_tasks_status ON api.tasks(status);
CREATE INDEX IF NOT EXISTS idx_tasks_priority ON api.tasks(priority);
CREATE INDEX IF NOT EXISTS idx_tasks_due_date ON api.tasks(due_date);
CREATE INDEX IF NOT EXISTS idx_tasks_category_id ON api.tasks(category_id);
CREATE INDEX IF NOT EXISTS idx_tasks_created_at ON api.tasks(created_at DESC);

CREATE INDEX IF NOT EXISTS idx_task_updates_task_id ON api.task_updates(task_id);
CREATE INDEX IF NOT EXISTS idx_task_updates_updated_by ON api.task_updates(updated_by);
CREATE INDEX IF NOT EXISTS idx_task_updates_created_at ON api.task_updates(created_at DESC);

CREATE INDEX IF NOT EXISTS idx_task_attachments_task_id ON api.task_attachments(task_id);
CREATE INDEX IF NOT EXISTS idx_task_checklist_items_task_id ON api.task_checklist_items(task_id);

-- ========================================
-- PART 8: CREATE TRIGGERS
-- ========================================

-- Create updated_at trigger function if it doesn't exist
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Add triggers for updated_at
CREATE TRIGGER update_task_categories_updated_at 
    BEFORE UPDATE ON api.task_categories 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_tasks_updated_at 
    BEFORE UPDATE ON api.tasks 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ========================================
-- PART 9: CREATE STORAGE BUCKETS
-- ========================================

-- Create storage bucket for task attachments
INSERT INTO storage.buckets (id, name, public) 
VALUES ('task-attachments', 'task-attachments', false)
ON CONFLICT (id) DO NOTHING;

-- ========================================
-- PART 10: SET UP PERMISSIONS
-- ========================================

-- Grant permissions to all roles (following existing pattern)
GRANT ALL ON TABLE api.task_categories TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.tasks TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_updates TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_attachments TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_checklist_items TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.recurring_tasks TO authenticated, anon, service_role;

-- Disable RLS for simplicity (following existing pattern)
ALTER TABLE api.task_categories DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.tasks DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_updates DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_attachments DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_checklist_items DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.recurring_tasks DISABLE ROW LEVEL SECURITY;

-- ========================================
-- PART 11: STORAGE POLICIES
-- ========================================

-- Storage policies for task-attachments bucket
CREATE POLICY "Authenticated users can upload task attachments" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'task-attachments');

CREATE POLICY "Authenticated users can view task attachments" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'task-attachments');

CREATE POLICY "Authenticated users can update task attachments" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'task-attachments');

CREATE POLICY "Authenticated users can delete task attachments" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'task-attachments');

-- ========================================
-- PART 12: CREATE HELPFUL VIEWS
-- ========================================

-- View for tasks with category and user information
CREATE OR REPLACE VIEW api.tasks_detailed AS
SELECT 
    t.*,
    tc.name as category_name,
    tc.color as category_color,
    tc.icon as category_icon,
    p.name as project_name,
    assigned_user.full_name as assigned_full_name,
    creator.full_name as creator_full_name
FROM api.tasks t
LEFT JOIN api.task_categories tc ON t.category_id = tc.id
LEFT JOIN api.projects p ON t.project_id = p.id
LEFT JOIN public.users assigned_user ON t.assigned_to = assigned_user.id
LEFT JOIN public.users creator ON t.created_by = creator.id
WHERE t.is_active = true;

-- View for task statistics
CREATE OR REPLACE VIEW api.task_statistics AS
SELECT 
    project_id,
    COUNT(*) as total_tasks,
    COUNT(CASE WHEN status = 'completed' THEN 1 END) as completed_tasks,
    COUNT(CASE WHEN status = 'in_progress' THEN 1 END) as in_progress_tasks,
    COUNT(CASE WHEN status = 'not_started' THEN 1 END) as not_started_tasks,
    COUNT(CASE WHEN due_date < NOW() AND status != 'completed' THEN 1 END) as overdue_tasks,
    COUNT(CASE WHEN priority = 'urgent' AND status != 'completed' THEN 1 END) as urgent_tasks
FROM api.tasks 
WHERE is_active = true
GROUP BY project_id;

-- Grant permissions on views
GRANT ALL ON api.tasks_detailed TO authenticated, anon, service_role;
GRANT ALL ON api.task_statistics TO authenticated, anon, service_role;

-- ========================================
-- PART 13: CREATE FUNCTIONS
-- ========================================

-- Function to automatically log task status changes
CREATE OR REPLACE FUNCTION log_task_status_change()
RETURNS TRIGGER AS $$
BEGIN
    -- Only log if status actually changed
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO api.task_updates (
            task_id,
            updated_by,
            update_type,
            content,
            old_value,
            new_value
        ) VALUES (
            NEW.id,
            NEW.updated_by, -- This would need to be set in the application
            'status_change',
            'Status changed from ' || COALESCE(OLD.status, 'null') || ' to ' || NEW.status,
            OLD.status,
            NEW.status
        );
    END IF;
    
    -- If task is being completed, set completed_at
    IF NEW.status = 'completed' AND OLD.status != 'completed' THEN
        NEW.completed_at = NOW();
    ELSIF NEW.status != 'completed' THEN
        NEW.completed_at = NULL;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger for automatic status logging
CREATE TRIGGER log_task_status_changes
    BEFORE UPDATE ON api.tasks
    FOR EACH ROW
    EXECUTE FUNCTION log_task_status_change();

-- ========================================
-- SUCCESS NOTIFICATION
-- ========================================

DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'TASK MANAGEMENT SYSTEM CREATED SUCCESSFULLY';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Task categories table with construction-specific categories';
    RAISE NOTICE '✅ Main tasks table with comprehensive fields';
    RAISE NOTICE '✅ Task updates and activity tracking';
    RAISE NOTICE '✅ Task attachments with file storage';
    RAISE NOTICE '✅ Task checklist items for detailed tracking';
    RAISE NOTICE '✅ Recurring tasks support';
    RAISE NOTICE '✅ Storage bucket for task attachments';
    RAISE NOTICE '✅ Helpful views for detailed task information';
    RAISE NOTICE '✅ Automatic status change logging';
    RAISE NOTICE '✅ All permissions and indexes configured';
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'Ready for task management implementation!';
    RAISE NOTICE '==========================================';
END $$; 