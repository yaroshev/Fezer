-- Allow assignees / collaborators to **upload** into `task-attachments` for work-session and task photos.
-- iOS paths: `tasks/{task_id}/{uuid}_{filename}` (see TaskService.uploadTaskAttachment).
-- Without INSERT access, non-creators fail storage.upload → end session never completes.

DROP POLICY IF EXISTS "task_attachments_insert_task_participants" ON storage.objects;

CREATE POLICY "task_attachments_insert_task_participants"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (
    bucket_id = 'task-attachments'
    AND (string_to_array(name, '/'))[1] = 'tasks'
    AND (
        EXISTS (
            SELECT 1
            FROM api.object t
            INNER JOIN api.org_member m ON m.org_id = t.org_id AND m.user_id = auth.uid()
            WHERE t.id = (string_to_array(name, '/'))[2]::uuid
              AND t.type = 'task'
        )
        OR api.user_has_granted_access_to_target((string_to_array(name, '/'))[2]::uuid)
    )
);

NOTIFY pgrst, 'reload schema';
