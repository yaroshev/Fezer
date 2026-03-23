-- Add company_id to tasks for ownership scoping.
-- NULL = personal task, non-NULL = company-owned task.
-- Also adds parent_company_id to companies for hierarchy support.
--
-- IMPORTANT: After running, get current view definitions with:
--   SELECT pg_get_viewdef('api.tasks_detailed'::regclass, true);
--   SELECT pg_get_viewdef('api.shared_tasks_detailed'::regclass, true);
-- Then verify the recreated views below match your production definitions
-- (minus the new company columns).

-- ============================================================
-- 1. Add company_id to api.tasks
-- ============================================================
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'tasks'
      AND column_name = 'company_id'
  ) THEN
    ALTER TABLE api.tasks
    ADD COLUMN company_id uuid REFERENCES api.companies(id) ON DELETE SET NULL;

    CREATE INDEX idx_tasks_company_id ON api.tasks (company_id)
      WHERE company_id IS NOT NULL;

    COMMENT ON COLUMN api.tasks.company_id
      IS 'Owning company. NULL = personal task.';
  END IF;
END $$;

-- ============================================================
-- 2. Add parent_company_id to api.companies (hierarchy)
-- ============================================================
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'companies'
      AND column_name = 'parent_company_id'
  ) THEN
    ALTER TABLE api.companies
    ADD COLUMN parent_company_id uuid REFERENCES api.companies(id) ON DELETE SET NULL;

    CREATE INDEX idx_companies_parent ON api.companies (parent_company_id)
      WHERE parent_company_id IS NOT NULL;

    COMMENT ON COLUMN api.companies.parent_company_id
      IS 'Parent company for sub-company hierarchy. NULL = top-level.';
  END IF;
END $$;

-- ============================================================
-- 3. Recreate views (must DROP because column order changes)
--    Drop shared_tasks_detailed first — it depends on tasks_detailed.
-- ============================================================

DROP VIEW IF EXISTS api.shared_tasks_detailed;
DROP VIEW IF EXISTS api.tasks_detailed;

CREATE VIEW api.tasks_detailed AS
SELECT
  t.id,
  t.title,
  t.description,
  t.category_id,
  t.project_id,
  t.company_id,
  t.priority,
  t.status,
  t.assigned_to,
  t.created_by,
  t.due_date,
  t.completed_at,
  t.estimated_hours,
  t.actual_hours,
  t.progress,
  t.location,
  t.safety_requirements,
  t.materials_needed,
  t.dependencies,
  t.instructions,
  t.template_id,
  t.created_at,
  t.updated_at,
  t.is_active,
  t.layer_id,
  t.annotation_x,
  t.annotation_y,
  t.task_photo_id,
  t.assignee_can_edit,
  t.assignee_can_complete,
  t.assignee_can_leave,
  t.parent_task_id,
  tc.name   AS category_name,
  tc.color  AS category_color,
  tc.icon   AS category_icon,
  p.name    AS project_name,
  p.location AS project_location,
  co.name   AS company_name,
  (au.first_name || ' ' || au.last_name) AS assigned_full_name,
  (cu.first_name || ' ' || cu.last_name) AS creator_full_name
FROM api.tasks t
LEFT JOIN api.task_categories tc ON t.category_id = tc.id
LEFT JOIN api.projects p ON t.project_id = p.id
LEFT JOIN api.companies co ON t.company_id = co.id
LEFT JOIN api.users au ON t.assigned_to = au.id
LEFT JOIN api.users cu ON t.created_by = cu.id;

-- 4. Recreate shared_tasks_detailed (depends on tasks_detailed)
CREATE VIEW api.shared_tasks_detailed AS
SELECT
  td.*,
  sc.user_id
FROM api.tasks_detailed td
JOIN api.task_collaborators sc ON sc.task_id = td.id;
