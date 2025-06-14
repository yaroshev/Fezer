-- Create users table in public schema
-- This migration creates the foundation users table that other migrations reference

-- ========================================
-- PART 1: CREATE USERS TABLE
-- ========================================

CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT UNIQUE NOT NULL,
    full_name TEXT,
    role TEXT DEFAULT 'user' CHECK (role IN ('admin', 'manager', 'user')),
    status TEXT DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'pending')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

-- ========================================
-- PART 2: CREATE BASIC RLS POLICIES
-- ========================================

-- Policy 1: Users can view all users (needed for user management)
CREATE POLICY "Users can view all users" ON public.users
    FOR SELECT
    TO authenticated
    USING (true);

-- Policy 2: Allow authenticated users to insert new users
CREATE POLICY "Authenticated users can insert users" ON public.users
    FOR INSERT
    TO authenticated
    WITH CHECK (true);

-- Policy 3: Allow authenticated users to update users
CREATE POLICY "Authenticated users can update users" ON public.users
    FOR UPDATE
    TO authenticated
    USING (true)
    WITH CHECK (true);

-- Policy 4: Allow authenticated users to delete users
CREATE POLICY "Authenticated users can delete users" ON public.users
    FOR DELETE
    TO authenticated
    USING (true);

-- ========================================
-- PART 3: GRANT PERMISSIONS
-- ========================================

GRANT ALL ON TABLE public.users TO authenticated, anon, service_role;

-- ========================================
-- PART 4: CREATE INDEXES
-- ========================================

CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_role ON public.users(role);
CREATE INDEX IF NOT EXISTS idx_users_status ON public.users(status);

-- ========================================
-- PART 5: CREATE API SCHEMA ALIAS (for backward compatibility)
-- ========================================

-- Create api schema if it doesn't exist
CREATE SCHEMA IF NOT EXISTS api;

-- Create a view in api schema that points to public.users
CREATE OR REPLACE VIEW api.users AS SELECT * FROM public.users;

-- Grant permissions on the view
GRANT ALL ON api.users TO authenticated, anon, service_role;

-- ========================================
-- PART 6: INSERT DEFAULT ADMIN USER
-- ========================================

INSERT INTO public.users (email, full_name, role, status) VALUES
    ('admin@mfc.local', 'Admin User', 'admin', 'active')
ON CONFLICT (email) DO NOTHING;

-- Final confirmation
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'USERS TABLE MIGRATION COMPLETED';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Users table created in public schema';
    RAISE NOTICE '✅ API schema view created for compatibility';
    RAISE NOTICE '✅ RLS policies configured';
    RAISE NOTICE '✅ Default admin user created';
    RAISE NOTICE '==========================================';
END $$; 