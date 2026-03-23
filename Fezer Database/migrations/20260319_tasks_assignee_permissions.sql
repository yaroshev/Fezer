-- Add assignee permission columns to tasks.
-- Creator can grant/revoke: can edit, can complete, can leave.
-- Idempotent: safe to run even if columns exist (will no-op).
--
-- NOTE: If api.tasks_detailed and api.shared_tasks_detailed are views that
-- select from tasks, recreate them to include assignee_can_edit,
-- assignee_can_complete, assignee_can_leave. Get current def with:
--   SELECT pg_get_viewdef('api.tasks_detailed'::regclass, true);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'tasks'
      AND column_name = 'assignee_can_edit'
  ) THEN
    ALTER TABLE api.tasks
    ADD COLUMN assignee_can_edit boolean NOT NULL DEFAULT false;

    COMMENT ON COLUMN api.tasks.assignee_can_edit IS 'Whether assignee can edit title, description, and fields';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'tasks'
      AND column_name = 'assignee_can_complete'
  ) THEN
    ALTER TABLE api.tasks
    ADD COLUMN assignee_can_complete boolean NOT NULL DEFAULT true;

    COMMENT ON COLUMN api.tasks.assignee_can_complete IS 'Whether assignee can mark the task as complete';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'tasks'
      AND column_name = 'assignee_can_leave'
  ) THEN
    ALTER TABLE api.tasks
    ADD COLUMN assignee_can_leave boolean NOT NULL DEFAULT false;

    COMMENT ON COLUMN api.tasks.assignee_can_leave IS 'Whether assignee can unassign themselves from the task';
  END IF;
END $$;
