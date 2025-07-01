-- Create Positions Schema
-- Migration: Add position management functionality

-- ========================================
-- PART 1: CREATE POSITIONS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.positions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title VARCHAR(255) NOT NULL UNIQUE,
    description TEXT,
    department VARCHAR(255),
    level VARCHAR(50), -- entry, mid, senior, executive
    created_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT true
);

-- ========================================
-- PART 2: CREATE USER POSITIONS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS api.user_positions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    position_id UUID NOT NULL REFERENCES api.positions(id) ON DELETE CASCADE,
    assigned_by UUID NOT NULL REFERENCES api.users(id) ON DELETE CASCADE,
    assigned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_primary BOOLEAN DEFAULT true,
    
    -- Ensure a user can only have one primary position per position
    UNIQUE(user_id, position_id)
);

-- ========================================
-- PART 3: CREATE INDEXES FOR PERFORMANCE
-- ========================================

CREATE INDEX IF NOT EXISTS idx_positions_department ON api.positions(department);
CREATE INDEX IF NOT EXISTS idx_positions_level ON api.positions(level);
CREATE INDEX IF NOT EXISTS idx_positions_created_by ON api.positions(created_by);
CREATE INDEX IF NOT EXISTS idx_user_positions_user_id ON api.user_positions(user_id);
CREATE INDEX IF NOT EXISTS idx_user_positions_position_id ON api.user_positions(position_id);
CREATE INDEX IF NOT EXISTS idx_user_positions_assigned_by ON api.user_positions(assigned_by);

-- ========================================
-- PART 4: ROW LEVEL SECURITY POLICIES
-- ========================================

-- Enable RLS on positions table
ALTER TABLE api.positions ENABLE ROW LEVEL SECURITY;

-- Positions can be viewed by authenticated users
CREATE POLICY "Authenticated users can view positions" ON api.positions
FOR SELECT TO authenticated
USING (true);

-- Only admins can create/update/delete positions
CREATE POLICY "Admins can manage positions" ON api.positions
FOR ALL TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM api.users 
        WHERE id = auth.uid() AND role = 'admin'
    )
);

-- Enable RLS on user_positions table
ALTER TABLE api.user_positions ENABLE ROW LEVEL SECURITY;

-- Users can view their own position assignments, admins can view all
CREATE POLICY "Users can view position assignments" ON api.user_positions
FOR SELECT TO authenticated
USING (
    user_id = auth.uid() 
    OR EXISTS (
        SELECT 1 FROM api.users 
        WHERE id = auth.uid() AND role = 'admin'
    )
);

-- Only admins can manage position assignments
CREATE POLICY "Admins can manage position assignments" ON api.user_positions
FOR ALL TO authenticated
USING (
    EXISTS (
        SELECT 1 FROM api.users 
        WHERE id = auth.uid() AND role = 'admin'
    )
);

-- ========================================
-- PART 5: TRIGGERS FOR UPDATED_AT
-- ========================================

CREATE TRIGGER update_positions_updated_at
    BEFORE UPDATE ON api.positions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ========================================
-- PART 6: INSERT SAMPLE POSITIONS
-- ========================================

-- Insert some common positions for demonstration
INSERT INTO api.positions (title, description, department, level, created_by) 
SELECT 
    'Project Manager',
    'Responsible for overseeing projects from start to finish',
    'Management',
    'mid',
    u.id
FROM api.users u 
WHERE u.role = 'admin' 
LIMIT 1
ON CONFLICT (title) DO NOTHING;

INSERT INTO api.positions (title, description, department, level, created_by) 
SELECT 
    'Senior Developer',
    'Lead developer responsible for complex development tasks',
    'Engineering',
    'senior',
    u.id
FROM api.users u 
WHERE u.role = 'admin' 
LIMIT 1
ON CONFLICT (title) DO NOTHING;

INSERT INTO api.positions (title, description, department, level, created_by) 
SELECT 
    'Site Foreman',
    'Supervises construction work on-site',
    'Construction',
    'mid',
    u.id
FROM api.users u 
WHERE u.role = 'admin' 
LIMIT 1
ON CONFLICT (title) DO NOTHING;

INSERT INTO api.positions (title, description, department, level, created_by) 
SELECT 
    'Client Relations Manager',
    'Manages client relationships and communications',
    'Client Services',
    'mid',
    u.id
FROM api.users u 
WHERE u.role = 'admin' 
LIMIT 1
ON CONFLICT (title) DO NOTHING; 