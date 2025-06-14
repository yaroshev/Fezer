-- Create projects table
-- Migration: Create the foundation projects table that other migrations reference

-- ========================================
-- PART 1: CREATE PROJECTS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.projects (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    status VARCHAR(50) DEFAULT 'planning' CHECK (status IN ('planning', 'active', 'on_hold', 'completed', 'cancelled')),
    start_date DATE,
    end_date DATE,
    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT TRUE
);

-- ========================================
-- PART 2: CREATE INDEXES FOR PERFORMANCE
-- ========================================

CREATE INDEX IF NOT EXISTS idx_projects_created_by ON api.projects(created_by);
CREATE INDEX IF NOT EXISTS idx_projects_status ON api.projects(status);
CREATE INDEX IF NOT EXISTS idx_projects_created_at ON api.projects(created_at DESC);

-- ========================================
-- PART 3: GRANT PERMISSIONS
-- ========================================

GRANT ALL ON TABLE api.projects TO authenticated, anon, service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO authenticated, anon, service_role;

-- ========================================
-- PART 4: DISABLE RLS FOR SIMPLICITY
-- ========================================

ALTER TABLE api.projects DISABLE ROW LEVEL SECURITY;

-- ========================================
-- PART 5: CREATE UPDATED_AT TRIGGER
-- ========================================

-- Create updated_at trigger function if it doesn't exist
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Create trigger for updated_at
CREATE TRIGGER update_projects_updated_at 
    BEFORE UPDATE ON api.projects 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ========================================
-- PART 6: ADD HELPFUL COMMENTS
-- ========================================

COMMENT ON TABLE api.projects IS 'Stores construction projects and their metadata';
COMMENT ON COLUMN api.projects.status IS 'Current status of the project (planning, active, on_hold, completed, cancelled)';

-- Final confirmation
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'PROJECTS TABLE MIGRATION COMPLETED';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Projects table created in api schema';
    RAISE NOTICE '✅ Indexes created for performance';
    RAISE NOTICE '✅ Permissions granted';
    RAISE NOTICE '✅ Triggers configured';
    RAISE NOTICE '==========================================';
END $$; 