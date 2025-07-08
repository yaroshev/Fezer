-- =======================================================
-- FIX FOR TASK WIDGET CONNECTION ISSUE  
-- =======================================================
-- Problem: tasks_detailed view missing 'instructions' and 'template_id' fields
-- Solution: Recreate the view with all required fields
-- 
-- INSTRUCTIONS:
-- 1. Go to your Supabase Dashboard → SQL Editor
-- 2. Copy and paste this entire SQL script
-- 3. Click "Run" to execute
-- =======================================================

CREATE OR REPLACE VIEW api.tasks_detailed AS
SELECT 
    t.id,
    t.title,
    t.description,
    t.category_id,
    t.project_id,
    t.priority,
    t.status,
    t.assigned_to,
    t.created_by,
    t.due_date,
    t.completed_at,
    t.estimated_hours,
    t.actual_hours,
    t.location,
    t.safety_requirements,
    t.materials_needed,
    t.dependencies,
    t.instructions,          -- ✅ FIXED: Added missing field
    t.template_id,           -- ✅ FIXED: Added missing field
    t.created_at,
    t.updated_at,
    t.is_active,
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

-- Grant permissions
GRANT SELECT ON api.tasks_detailed TO authenticated, anon, service_role;

-- =======================================================
-- SUCCESS! Your task widget should now work correctly.
-- ======================================================= 