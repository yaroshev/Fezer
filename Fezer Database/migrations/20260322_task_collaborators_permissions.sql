-- Per-collaborator permissions on api.task_collaborators (mirrors assignee flags on tasks).
-- Idempotent: skips if columns already exist.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'task_collaborators'
      AND column_name = 'can_edit'
  ) THEN
    ALTER TABLE api.task_collaborators
      ADD COLUMN can_edit boolean NOT NULL DEFAULT false;
    COMMENT ON COLUMN api.task_collaborators.can_edit IS 'Collaborator may edit title, description, and fields';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'task_collaborators'
      AND column_name = 'can_complete'
  ) THEN
    ALTER TABLE api.task_collaborators
      ADD COLUMN can_complete boolean NOT NULL DEFAULT true;
    COMMENT ON COLUMN api.task_collaborators.can_complete IS 'Collaborator may mark the task complete';
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'task_collaborators'
      AND column_name = 'can_leave'
  ) THEN
    ALTER TABLE api.task_collaborators
      ADD COLUMN can_leave boolean NOT NULL DEFAULT true;
    COMMENT ON COLUMN api.task_collaborators.can_leave IS 'Collaborator may remove themselves from the task';
  END IF;
END $$;

-- If UPDATE from the app fails with RLS, add a policy so task creator or assignee (with assignee_can_edit)
-- may update collaborator rows for their task. Example (adjust names if policies already exist):
--
-- CREATE POLICY task_collaborators_update_by_managers ON api.task_collaborators
--   FOR UPDATE TO authenticated
--   USING (
--     EXISTS (
--       SELECT 1 FROM api.tasks t
--       WHERE t.id = task_collaborators.task_id
--         AND (
--           t.created_by = auth.uid()
--           OR (t.assigned_to = auth.uid() AND COALESCE(t.assignee_can_edit, false))
--         )
--     )
--   )
--   WITH CHECK (
--     EXISTS (
--       SELECT 1 FROM api.tasks t
--       WHERE t.id = task_collaborators.task_id
--         AND (
--           t.created_by = auth.uid()
--           OR (t.assigned_to = auth.uid() AND COALESCE(t.assignee_can_edit, false))
--         )
--     )
--   );
