-- Add start_date to tasks for scheduling.
-- When start_date is in the future, task is upcoming; when today or past, task is "now".
-- Idempotent: safe to re-run.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'tasks'
      AND column_name = 'start_date'
  ) THEN
    ALTER TABLE api.tasks
    ADD COLUMN start_date timestamptz;

    CREATE INDEX idx_tasks_start_date ON api.tasks (start_date)
      WHERE start_date IS NOT NULL;

    COMMENT ON COLUMN api.tasks.start_date
      IS 'When work can begin. Future = upcoming; today or past = now.';
  END IF;
END $$;

-- Recreate tasks_detailed to include start_date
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
  t.location_id,
  t.priority,
  t.status,
  t.assigned_to,
  t.created_by,
  t.start_date,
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
  loc.name  AS location_name,
  loc.code  AS location_code,
  loc.location_type::text AS location_type_name,
  api.location_path(t.location_id) AS location_path,
  (au.first_name || ' ' || au.last_name) AS assigned_full_name,
  (cu.first_name || ' ' || cu.last_name) AS creator_full_name
FROM api.tasks t
LEFT JOIN api.task_categories tc ON t.category_id = tc.id
LEFT JOIN api.projects p ON t.project_id = p.id
LEFT JOIN api.companies co ON t.company_id = co.id
LEFT JOIN api.locations loc ON t.location_id = loc.id
LEFT JOIN api.users au ON t.assigned_to = au.id
LEFT JOIN api.users cu ON t.created_by = cu.id;

CREATE VIEW api.shared_tasks_detailed AS
SELECT
  td.*,
  sc.user_id
FROM api.tasks_detailed td
JOIN api.task_collaborators sc ON sc.task_id = td.id;
