-- Create task attachments schema and storage bucket

-- First create the storage bucket for task attachments
INSERT INTO storage.buckets (id, name, public, avif_autodetection, file_size_limit, allowed_mime_types)
VALUES (
    'task-attachments',
    'task-attachments',
    false, -- not public, require authentication
    false, -- no AVIF autodetection
    52428800, -- 50MB file size limit
    ARRAY[
        'image/jpeg',
        'image/png',
        'image/gif',
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation'
    ]::text[]
);

-- Create the task_attachments table
CREATE TABLE IF NOT EXISTS public.task_attachments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES public.tasks(id) ON DELETE CASCADE,
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    file_type TEXT NOT NULL,
    file_size BIGINT NOT NULL,
    uploaded_by UUID NOT NULL REFERENCES auth.users(id),
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()),
    
    CONSTRAINT task_attachments_file_path_key UNIQUE (file_path)
);

-- Create an api view for task attachments
CREATE OR REPLACE VIEW api.task_attachments AS
    SELECT * FROM public.task_attachments;

-- Set up RLS policies for task attachments
ALTER TABLE public.task_attachments ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view attachments for tasks they created or are assigned to
CREATE POLICY "Users can view task attachments they have access to" ON public.task_attachments
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM public.tasks t
            WHERE t.id = task_attachments.task_id
            AND (
                t.created_by = auth.uid() OR
                t.assigned_to = auth.uid() OR
                EXISTS (
                    SELECT 1 FROM public.task_team_assignments tta
                    WHERE tta.task_id = t.id
                    AND tta.team_id IN (
                        SELECT team_id FROM public.team_members
                        WHERE user_id = auth.uid()
                    )
                )
            )
        )
    );

-- Policy: Users can upload attachments to tasks they created or are assigned to
CREATE POLICY "Users can upload attachments to their tasks" ON public.task_attachments
    FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.tasks t
            WHERE t.id = task_id
            AND (
                t.created_by = auth.uid() OR
                t.assigned_to = auth.uid() OR
                EXISTS (
                    SELECT 1 FROM public.task_team_assignments tta
                    WHERE tta.task_id = t.id
                    AND tta.team_id IN (
                        SELECT team_id FROM public.team_members
                        WHERE user_id = auth.uid()
                    )
                )
            )
        )
    );

-- Policy: Users can delete attachments from tasks they created
CREATE POLICY "Users can delete their own task attachments" ON public.task_attachments
    FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM public.tasks t
            WHERE t.id = task_attachments.task_id
            AND t.created_by = auth.uid()
        )
    );

-- Grant access to authenticated users
GRANT ALL ON public.task_attachments TO authenticated;
GRANT ALL ON api.task_attachments TO authenticated;

-- Create storage policies for task-attachments bucket
INSERT INTO storage.policies (name, definition, bucket_id)
VALUES
(
    'Authenticated users can upload task attachments',
    '(role() = ''authenticated''::text)',
    'task-attachments'
),
(
    'Users can view task attachments they have access to',
    '(role() = ''authenticated''::text AND (EXISTS (SELECT 1 FROM public.task_attachments ta JOIN public.tasks t ON t.id = ta.task_id WHERE storage.foldername(objects.name)::uuid = t.id AND (t.created_by = auth.uid() OR t.assigned_to = auth.uid()))))',
    'task-attachments'
);

-- Add indexes for performance
CREATE INDEX idx_task_attachments_task_id ON public.task_attachments(task_id);
CREATE INDEX idx_task_attachments_uploaded_by ON public.task_attachments(uploaded_by);

-- Create function to get task attachment URL
CREATE OR REPLACE FUNCTION public.get_task_attachment_url(file_path text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/task-attachments/' || file_path;
END;
$$;

-- Grant access to authenticated users
GRANT ALL ON FUNCTION public.get_task_attachment_url TO authenticated; 