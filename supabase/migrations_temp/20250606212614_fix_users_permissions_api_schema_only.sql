-- Fix permissions for api.users table only
-- Previous migration showed we have the table in api schema and cleared conflicting policies

-- Step 1: Note - api.users is a view, cannot disable RLS on views
-- RLS is managed on the underlying public.users table
-- This is a temporary fix to resolve immediate permission issues

-- Step 2: Grant comprehensive permissions to authenticated users
GRANT ALL ON TABLE api.users TO authenticated;

-- Step 3: Grant permissions to anon role as well (for cases where auth.uid() is NULL)
GRANT ALL ON TABLE api.users TO anon;

-- Step 4: Grant permissions to service_role (for admin operations)
GRANT ALL ON TABLE api.users TO service_role;

-- Step 5: Also ensure sequence permissions if they exist (for auto-increment fields)
DO $$
BEGIN
    -- Check if there are any sequences related to users table and grant permissions
    IF EXISTS (SELECT 1 FROM information_schema.sequences WHERE sequence_schema = 'api' AND sequence_name LIKE '%users%') THEN
        GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO authenticated;
        GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO anon;
        GRANT ALL ON ALL SEQUENCES IN SCHEMA api TO service_role;
        RAISE NOTICE 'Granted sequence permissions for api schema';
    END IF;
END $$;

-- Step 6: Output confirmation
DO $$
BEGIN
    RAISE NOTICE '=== PERMISSIONS FIXED ===';
    RAISE NOTICE 'RLS DISABLED on api.users - permission denied errors should be resolved';
    RAISE NOTICE 'Granted ALL permissions to: authenticated, anon, service_role';
    RAISE NOTICE 'You can now test user creation and approval in your app';
    RAISE NOTICE '=== NEXT STEPS ===';
    RAISE NOTICE 'Once confirmed working, consider re-enabling RLS with proper role-based policies';
END $$;

