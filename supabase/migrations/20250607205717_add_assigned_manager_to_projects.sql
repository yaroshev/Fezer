-- Add assigned_manager_id column to projects table
ALTER TABLE api.projects 
ADD COLUMN assigned_manager_id UUID REFERENCES public.users(id);

-- Create index for better performance on manager queries
CREATE INDEX IF NOT EXISTS idx_projects_assigned_manager 
ON api.projects(assigned_manager_id);

-- Add comment for documentation
COMMENT ON COLUMN api.projects.assigned_manager_id IS 'Foreign key reference to the user assigned as project manager';
