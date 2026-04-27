-- Optional: if attachment rows load but previews/downloads fail, storage RLS is blocking the bucket.
-- Paths are `{taskId}/{uuid}-{filename}` (see iOS uploadToTaskAttachmentsBucket).
-- Run in Supabase SQL Editor after verifying bucket id is `task-attachments`.

-- Allow org members (task in their org) OR task collaborators (granted_access) to read objects in that prefix.

DROP POLICY IF EXISTS "task_attachments_select_collaborators" ON storage.objects;

CREATE POLICY "task_attachments_select_collaborators"
ON storage.objects FOR SELECT TO authenticated
USING (
    bucket_id = 'task-attachments'
    AND (
        EXISTS (
            SELECT 1
            FROM api.relationship g
            WHERE g.target_id = (split_part(name, '/', 1))::uuid
              AND g.predicate = 'granted_access'
              AND g.valid_until IS NULL
              AND g.subject_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1
            FROM api.object t
            INNER JOIN api.org_member m ON m.org_id = t.org_id AND m.user_id = auth.uid()
            WHERE t.id = (split_part(name, '/', 1))::uuid
              AND t.type = 'task'
        )
    )
);
