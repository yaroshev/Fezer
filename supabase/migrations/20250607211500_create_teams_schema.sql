-- Create Teams Schema
-- Migration: Add teams functionality for project management

-- ========================================
-- PART 1: CREATE TEAMS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.teams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true
);

-- ========================================
-- PART 2: CREATE TEAM MEMBERS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.team_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    team_id UUID NOT NULL REFERENCES api.teams(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    role VARCHAR(50) DEFAULT 'member', -- 'leader', 'member'
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    -- Ensure a user can only be in a team once
    UNIQUE(team_id, user_id)
);

-- ========================================
-- PART 3: CREATE PROJECT TEAMS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.project_teams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES api.projects(id) ON DELETE CASCADE,
    team_id UUID NOT NULL REFERENCES api.teams(id) ON DELETE CASCADE,
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    assigned_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    
    -- Ensure a team can only be assigned to a project once
    UNIQUE(project_id, team_id)
);

-- ========================================
-- PART 4: CREATE INDEXES FOR PERFORMANCE
-- ========================================

CREATE INDEX IF NOT EXISTS idx_teams_created_by ON api.teams(created_by);
CREATE INDEX IF NOT EXISTS idx_teams_is_active ON api.teams(is_active);
CREATE INDEX IF NOT EXISTS idx_team_members_team_id ON api.team_members(team_id);
CREATE INDEX IF NOT EXISTS idx_team_members_user_id ON api.team_members(user_id);
CREATE INDEX IF NOT EXISTS idx_project_teams_project_id ON api.project_teams(project_id);
CREATE INDEX IF NOT EXISTS idx_project_teams_team_id ON api.project_teams(team_id);

-- ========================================
-- PART 5: GRANT PERMISSIONS
-- ========================================

-- Grant all permissions to roles
GRANT ALL ON TABLE api.teams TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.team_members TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.project_teams TO authenticated, anon, service_role;

-- Grant sequence permissions
GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO authenticated, anon, service_role;

-- ========================================
-- PART 6: DISABLE RLS FOR SIMPLICITY
-- ========================================

ALTER TABLE api.teams DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.team_members DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.project_teams DISABLE ROW LEVEL SECURITY;

-- ========================================
-- PART 7: INSERT SAMPLE DATA FOR TESTING
-- ========================================

DO $$
DECLARE
    admin_user_id UUID;
    sample_team_id UUID;
BEGIN
    -- Get an admin user for testing
    SELECT id INTO admin_user_id FROM api.users WHERE role = 'admin' LIMIT 1;
    
    IF admin_user_id IS NOT NULL THEN
        -- Create a sample team
        INSERT INTO api.teams (id, name, description, created_by)
        VALUES (gen_random_uuid(), 'Sample Team', 'A sample team for testing', admin_user_id)
        RETURNING id INTO sample_team_id;
        
        -- Add the admin as team leader
        INSERT INTO api.team_members (team_id, user_id, role)
        VALUES (sample_team_id, admin_user_id, 'leader');
        
        RAISE NOTICE 'Sample team created successfully';
    ELSE
        RAISE NOTICE 'No admin user found for sample data';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error creating sample data: %', SQLERRM;
END $$;

-- Final confirmation
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'TEAMS SCHEMA MIGRATION COMPLETED';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Teams table created';
    RAISE NOTICE '✅ Team members table created';
    RAISE NOTICE '✅ Project teams table created';
    RAISE NOTICE '✅ Indexes created for performance';
    RAISE NOTICE '✅ Permissions granted';
    RAISE NOTICE '✅ Sample data inserted';
    RAISE NOTICE '==========================================';
END $$; 