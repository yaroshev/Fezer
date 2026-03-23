-- Add comment and attachments support to task checklist items.
-- 1. Add comment column to task_checklist_items
-- 2. Create task_checklist_item_attachments table
-- Idempotent: safe to run even if columns/table exist.
--
-- Storage: Files are stored in the existing task-attachments bucket under
-- path task_checklist_items/{checklist_item_id}/{uuid}_{filename}.
-- Ensure the bucket policy allows uploads to task_checklist_items/*.

-- Add comment column
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'task_checklist_items'
      AND column_name = 'comment'
  ) THEN
    ALTER TABLE api.task_checklist_items
    ADD COLUMN comment TEXT;

    COMMENT ON COLUMN api.task_checklist_items.comment IS 'Optional comment/notes for this checklist item';
  END IF;
END $$;

-- Create task_checklist_item_attachments table
CREATE TABLE IF NOT EXISTS api.task_checklist_item_attachments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  checklist_item_id UUID NOT NULL REFERENCES api.task_checklist_items(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_path TEXT NOT NULL,
  file_type TEXT NOT NULL,
  file_size BIGINT NOT NULL,
  uploaded_by UUID REFERENCES api.users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_task_checklist_item_attachments_checklist_item_id
  ON api.task_checklist_item_attachments(checklist_item_id);

COMMENT ON TABLE api.task_checklist_item_attachments IS 'File attachments linked to task checklist items';

-- RLS: enable and mirror task_attachments-style access (users who can access the task can access attachments)
ALTER TABLE api.task_checklist_item_attachments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS task_checklist_item_attachments_select ON api.task_checklist_item_attachments;
DROP POLICY IF EXISTS task_checklist_item_attachments_insert ON api.task_checklist_item_attachments;
DROP POLICY IF EXISTS task_checklist_item_attachments_delete ON api.task_checklist_item_attachments;

-- Allow read for users who can see the task (assignee, collaborator, or task owner)
CREATE POLICY task_checklist_item_attachments_select ON api.task_checklist_item_attachments
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM api.task_checklist_items tci
      JOIN api.tasks t ON t.id = tci.task_id
      WHERE tci.id = checklist_item_id
        AND (
          t.assigned_to = auth.uid()
          OR t.created_by = auth.uid()
          OR EXISTS (SELECT 1 FROM api.task_collaborators tc WHERE tc.task_id = t.id AND tc.user_id = auth.uid())
        )
    )
  );

-- Allow insert for same users
CREATE POLICY task_checklist_item_attachments_insert ON api.task_checklist_item_attachments
  FOR INSERT
  WITH CHECK (
    auth.uid() IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM api.task_checklist_items tci
      JOIN api.tasks t ON t.id = tci.task_id
      WHERE tci.id = checklist_item_id
        AND (
          t.assigned_to = auth.uid()
          OR t.created_by = auth.uid()
          OR EXISTS (SELECT 1 FROM api.task_collaborators tc WHERE tc.task_id = t.id AND tc.user_id = auth.uid())
        )
    )
  );

-- Allow delete for same users
CREATE POLICY task_checklist_item_attachments_delete ON api.task_checklist_item_attachments
  FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM api.task_checklist_items tci
      JOIN api.tasks t ON t.id = tci.task_id
      WHERE tci.id = checklist_item_id
        AND (
          t.assigned_to = auth.uid()
          OR t.created_by = auth.uid()
          OR EXISTS (SELECT 1 FROM api.task_collaborators tc WHERE tc.task_id = t.id AND tc.user_id = auth.uid())
        )
    )
  );
