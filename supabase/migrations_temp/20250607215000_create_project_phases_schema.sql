-- Create project_phases table in api schema
CREATE TABLE api.project_phases (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES api.projects(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    start_date DATE,
    end_date DATE,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for better performance
CREATE INDEX idx_project_phases_project_id ON api.project_phases(project_id);
CREATE INDEX idx_project_phases_created_at ON api.project_phases(created_at DESC);

-- Create updated_at trigger function if it doesn't exist
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Create trigger for updated_at
CREATE TRIGGER update_project_phases_updated_at 
    BEFORE UPDATE ON api.project_phases 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Grant comprehensive permissions to all roles
GRANT ALL ON TABLE api.project_phases TO authenticated, anon, service_role;

-- Disable RLS for simplicity (following existing pattern)
ALTER TABLE api.project_phases DISABLE ROW LEVEL SECURITY;

-- Add helpful comments
COMMENT ON TABLE api.project_phases IS 'Stores project phases for organizing project workflow';
COMMENT ON COLUMN api.project_phases.project_id IS 'Reference to the parent project';
COMMENT ON COLUMN api.project_phases.name IS 'Name of the phase (e.g., "Foundation", "Framing", "Finishing")';
COMMENT ON COLUMN api.project_phases.start_date IS 'Planned start date for the phase';
COMMENT ON COLUMN api.project_phases.end_date IS 'Planned end date for the phase';
COMMENT ON COLUMN api.project_phases.description IS 'Optional description of the phase';

-- Success notification
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'PROJECT PHASES SCHEMA CREATED SUCCESSFULLY';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ project_phases table created in api schema';
    RAISE NOTICE '✅ All permissions granted';
    RAISE NOTICE '✅ Phase management functionality ready to use';
    RAISE NOTICE '==========================================';
END $$; 