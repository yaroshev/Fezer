-- Enhanced Task Management Schema
-- Migration: Add comprehensive task management with team support, drawings, and templates

-- ========================================
-- PART 1: UPDATE EXISTING TASKS TABLE
-- ========================================

-- Add new columns to existing tasks table
ALTER TABLE api.tasks 
ADD COLUMN IF NOT EXISTS instructions TEXT,
ADD COLUMN IF NOT EXISTS template_id UUID;

-- Add foreign key constraint for template_id (will be created below)
-- This will be added after creating the templates table

-- ========================================
-- PART 2: CREATE TASK TEAM ASSIGNMENTS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_team_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    team_id UUID NOT NULL REFERENCES api.teams(id) ON DELETE CASCADE,
    assigned_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Ensure a team can only be assigned to a task once
    UNIQUE(task_id, team_id)
);

-- ========================================
-- PART 3: CREATE TASK DRAWINGS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_drawings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES api.tasks(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    file_path VARCHAR(500) NOT NULL, -- Path in Supabase storage
    file_name VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL,
    file_type VARCHAR(50) NOT NULL, -- pdf, jpg, png, etc.
    drawing_type VARCHAR(50) DEFAULT 'progress_photo', -- before_photo, after_photo, progress_photo, technical_drawing, reference
    uploaded_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ========================================
-- PART 4: CREATE TASK TEMPLATES TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_templates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    category_id UUID REFERENCES api.task_categories(id) ON DELETE SET NULL,
    default_priority VARCHAR(50) DEFAULT 'medium', -- low, medium, high, urgent
    estimated_hours DECIMAL(5,2),
    location VARCHAR(255),
    safety_requirements TEXT,
    materials_needed TEXT,
    instructions TEXT,
    created_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true
);

-- ========================================
-- PART 5: CREATE TASK CHECKLIST TEMPLATES TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.task_checklist_templates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    template_id UUID NOT NULL REFERENCES api.task_templates(id) ON DELETE CASCADE,
    item_text TEXT NOT NULL,
    is_required BOOLEAN DEFAULT false,
    sort_order INTEGER DEFAULT 0
);

-- ========================================
-- PART 6: ADD FOREIGN KEY FOR TEMPLATE_ID
-- ========================================

-- Now add the foreign key constraint for template_id
ALTER TABLE api.tasks 
ADD CONSTRAINT fk_tasks_template_id 
FOREIGN KEY (template_id) REFERENCES api.task_templates(id) ON DELETE SET NULL;

-- ========================================
-- PART 7: CREATE INDEXES FOR PERFORMANCE
-- ========================================

-- Task team assignments indexes
CREATE INDEX IF NOT EXISTS idx_task_team_assignments_task_id ON api.task_team_assignments(task_id);
CREATE INDEX IF NOT EXISTS idx_task_team_assignments_team_id ON api.task_team_assignments(team_id);
CREATE INDEX IF NOT EXISTS idx_task_team_assignments_assigned_by ON api.task_team_assignments(assigned_by);

-- Task drawings indexes
CREATE INDEX IF NOT EXISTS idx_task_drawings_task_id ON api.task_drawings(task_id);
CREATE INDEX IF NOT EXISTS idx_task_drawings_uploaded_by ON api.task_drawings(uploaded_by);
CREATE INDEX IF NOT EXISTS idx_task_drawings_drawing_type ON api.task_drawings(drawing_type);
CREATE INDEX IF NOT EXISTS idx_task_drawings_created_at ON api.task_drawings(created_at DESC);

-- Task templates indexes
CREATE INDEX IF NOT EXISTS idx_task_templates_category_id ON api.task_templates(category_id);
CREATE INDEX IF NOT EXISTS idx_task_templates_created_by ON api.task_templates(created_by);
CREATE INDEX IF NOT EXISTS idx_task_templates_is_active ON api.task_templates(is_active);

-- Task checklist templates indexes
CREATE INDEX IF NOT EXISTS idx_task_checklist_templates_template_id ON api.task_checklist_templates(template_id);
CREATE INDEX IF NOT EXISTS idx_task_checklist_templates_sort_order ON api.task_checklist_templates(sort_order);

-- Enhanced tasks table indexes
CREATE INDEX IF NOT EXISTS idx_tasks_template_id ON api.tasks(template_id);
CREATE INDEX IF NOT EXISTS idx_tasks_instructions ON api.tasks USING gin(to_tsvector('english', instructions));

-- ========================================
-- PART 8: CREATE STORAGE BUCKET FOR TASK DRAWINGS
-- ========================================

-- Create storage bucket for task drawings (if not exists)
INSERT INTO storage.buckets (id, name, public) 
VALUES ('task-drawings', 'task-drawings', false)
ON CONFLICT (id) DO NOTHING;

-- ========================================
-- PART 9: STORAGE POLICIES FOR TASK DRAWINGS
-- ========================================

-- Allow authenticated users to upload task drawings
CREATE POLICY "Authenticated users can upload task drawings" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'task-drawings');

-- Allow authenticated users to view task drawings
CREATE POLICY "Authenticated users can view task drawings" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'task-drawings');

-- Allow authenticated users to update task drawings
CREATE POLICY "Authenticated users can update task drawings" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'task-drawings');

-- Allow authenticated users to delete task drawings
CREATE POLICY "Authenticated users can delete task drawings" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'task-drawings');

-- ========================================
-- PART 10: GRANT PERMISSIONS
-- ========================================

-- Grant all permissions to roles
GRANT ALL ON TABLE api.task_team_assignments TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_drawings TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_templates TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.task_checklist_templates TO authenticated, anon, service_role;

-- Grant sequence permissions
GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO authenticated, anon, service_role;

-- ========================================
-- PART 11: DISABLE RLS FOR SIMPLICITY
-- ========================================

ALTER TABLE api.task_team_assignments DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_drawings DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_templates DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.task_checklist_templates DISABLE ROW LEVEL SECURITY;

-- ========================================
-- PART 12: CREATE TRIGGERS FOR UPDATED_AT
-- ========================================

CREATE TRIGGER update_task_drawings_updated_at
    BEFORE UPDATE ON api.task_drawings
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_task_templates_updated_at
    BEFORE UPDATE ON api.task_templates
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ========================================
-- PART 13: INSERT SAMPLE TASK TEMPLATES
-- ========================================

DO $$
DECLARE
    admin_user_id UUID;
    foundation_category_id UUID;
    safety_category_id UUID;
    quality_category_id UUID;
    template_id UUID;
BEGIN
    -- Get admin user and categories
    SELECT id INTO admin_user_id FROM api.users WHERE role = 'admin' LIMIT 1;
    SELECT id INTO foundation_category_id FROM api.task_categories WHERE name = 'Foundation' LIMIT 1;
    SELECT id INTO safety_category_id FROM api.task_categories WHERE name = 'Safety' LIMIT 1;
    SELECT id INTO quality_category_id FROM api.task_categories WHERE name = 'Quality Control' LIMIT 1;
    
    IF admin_user_id IS NOT NULL THEN
        -- Foundation Inspection Template
        template_id := gen_random_uuid();
        INSERT INTO api.task_templates (
            id, name, description, category_id, default_priority, estimated_hours,
            safety_requirements, materials_needed, instructions, created_by
        ) VALUES (
            template_id,
            'Foundation Inspection',
            'Complete foundation inspection checklist before concrete pour',
            foundation_category_id,
            'high',
            2.0,
            'Safety vest, hard hat, safety boots required',
            'Measuring tape, level, inspection forms',
            'Verify all forms are secure, check reinforcement placement, measure dimensions according to plans',
            admin_user_id
        );
        
        -- Add checklist items for foundation inspection
        INSERT INTO api.task_checklist_templates (template_id, item_text, is_required, sort_order) VALUES
        (template_id, 'Check form alignment and level', true, 1),
        (template_id, 'Verify reinforcement placement and spacing', true, 2),
        (template_id, 'Measure foundation dimensions', true, 3),
        (template_id, 'Check for proper drainage slope', true, 4),
        (template_id, 'Take before photos', false, 5),
        (template_id, 'Complete inspection form', true, 6);
        
        -- Daily Safety Check Template
        template_id := gen_random_uuid();
        INSERT INTO api.task_templates (
            id, name, description, category_id, default_priority, estimated_hours,
            safety_requirements, materials_needed, instructions, created_by
        ) VALUES (
            template_id,
            'Daily Safety Check',
            'Morning safety inspection of work area and equipment',
            safety_category_id,
            'urgent',
            0.5,
            'Full PPE required for site inspection',
            'Safety checklist, camera for documentation',
            'Inspect all work areas for hazards, check equipment condition, verify PPE compliance',
            admin_user_id
        );
        
        -- Add checklist items for safety check
        INSERT INTO api.task_checklist_templates (template_id, item_text, is_required, sort_order) VALUES
        (template_id, 'Check scaffolding and fall protection', true, 1),
        (template_id, 'Inspect electrical equipment and cords', true, 2),
        (template_id, 'Verify first aid kit is stocked', true, 3),
        (template_id, 'Check for proper signage and barriers', true, 4),
        (template_id, 'Document any safety concerns with photos', false, 5);
        
        -- Quality Control Template
        template_id := gen_random_uuid();
        INSERT INTO api.task_templates (
            id, name, description, category_id, default_priority, estimated_hours,
            safety_requirements, materials_needed, instructions, created_by
        ) VALUES (
            template_id,
            'End of Day Quality Check',
            'Review work completed and document progress',
            quality_category_id,
            'medium',
            1.0,
            'Standard PPE',
            'Camera, measuring tools, quality forms',
            'Review all work completed during the day, take progress photos, note any issues or deviations',
            admin_user_id
        );
        
        -- Add checklist items for quality control
        INSERT INTO api.task_checklist_templates (template_id, item_text, is_required, sort_order) VALUES
        (template_id, 'Review work against plans and specifications', true, 1),
        (template_id, 'Take progress photos', true, 2),
        (template_id, 'Document any issues or deviations', true, 3),
        (template_id, 'Update project timeline if needed', false, 4),
        (template_id, 'Prepare materials list for next day', false, 5);
    END IF;
END $$;

-- ========================================
-- PART 14: UPDATE NOTIFICATION TYPES (if notifications table exists)
-- ========================================

-- Update notification type constraint to include task notifications
DO $$
BEGIN
    -- Check if notifications table exists in public schema
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'notifications'
    ) THEN
        -- Drop existing constraint if it exists
        IF EXISTS (
            SELECT 1 FROM information_schema.table_constraints 
            WHERE constraint_name = 'notifications_type_check' 
            AND table_name = 'notifications'
            AND table_schema = 'public'
        ) THEN
            ALTER TABLE public.notifications DROP CONSTRAINT notifications_type_check;
        END IF;
        
        -- Add new constraint with task notification types
        ALTER TABLE public.notifications ADD CONSTRAINT notifications_type_check 
        CHECK (type IN (
            'swap_request',
            'swap_response', 
            'tool_reminder',
            'system_alert',
            'access_request',
            'task_assigned',
            'task_due_reminder',
            'task_completed',
            'task_overdue'
        ));
        
        RAISE NOTICE '✅ Updated notifications type constraint to include task notifications';
    ELSE
        RAISE NOTICE '⚠️ Notifications table not found - skipping notification type constraint update';
    END IF;
END $$;

-- ========================================
-- PART 15: CREATE TASK NOTIFICATION FUNCTION (if notifications table exists)
-- ========================================

-- Create notification function only if notifications table exists
DO $$
BEGIN
    -- Check if notifications table exists
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'notifications'
    ) THEN
        -- Create notification function
        CREATE OR REPLACE FUNCTION notify_task_assignment() RETURNS TRIGGER AS $trigger$
        BEGIN
            -- Send notification to assigned user
            IF NEW.assigned_to IS NOT NULL THEN
                INSERT INTO public.notifications (
                    id, user_id, title, message, type, related_id, is_read, created_at
                ) VALUES (
                    gen_random_uuid(),
                    NEW.assigned_to,
                    'New Task Assigned',
                    'You have been assigned a new task: ' || NEW.title,
                    'task_assigned',
                    NEW.id::text,
                    false,
                    NOW()
                );
            END IF;
            
            -- Send notifications to team members if teams are assigned
            -- This will be handled in the application layer for team assignments
            
            RETURN NEW;
        END;
        $trigger$ LANGUAGE plpgsql;

        -- Create trigger for task assignment notifications
        CREATE TRIGGER task_assignment_notification
            AFTER INSERT ON api.tasks
            FOR EACH ROW
            EXECUTE FUNCTION notify_task_assignment();
            
        RAISE NOTICE '✅ Task notification function and trigger created';
    ELSE
        RAISE NOTICE '⚠️ Notifications table not found - skipping task notification setup';
    END IF;
END $$;

-- ========================================
-- PART 16: ADD HELPFUL COMMENTS
-- ========================================

COMMENT ON TABLE api.task_team_assignments IS 'Associates teams with tasks for collaborative work';
COMMENT ON TABLE api.task_drawings IS 'Stores task-related drawings, photos, and documentation';
COMMENT ON TABLE api.task_templates IS 'Reusable task templates for common work types';
COMMENT ON TABLE api.task_checklist_templates IS 'Checklist items for task templates';

COMMENT ON COLUMN api.tasks.instructions IS 'Detailed instructions for completing the task';
COMMENT ON COLUMN api.tasks.template_id IS 'Reference to template if task was created from template';
COMMENT ON COLUMN api.task_drawings.drawing_type IS 'Type of drawing: before_photo, after_photo, progress_photo, technical_drawing, reference';
COMMENT ON COLUMN api.task_templates.default_priority IS 'Default priority when creating tasks from this template';

-- Success notification
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'ENHANCED TASK MANAGEMENT SCHEMA CREATED SUCCESSFULLY';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Enhanced tasks table with instructions and template support';
    RAISE NOTICE '✅ Task team assignments table created';
    RAISE NOTICE '✅ Task drawings table created';
    RAISE NOTICE '✅ Task templates table created';
    RAISE NOTICE '✅ Task checklist templates table created';
    RAISE NOTICE '✅ Storage bucket "task-drawings" configured';
    RAISE NOTICE '✅ All permissions granted';
    RAISE NOTICE '✅ Sample task templates inserted';
    RAISE NOTICE '✅ Task notification system configured';
    RAISE NOTICE '✅ Enhanced task management ready to use';
    RAISE NOTICE '==========================================';
END $$; 