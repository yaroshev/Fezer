-- Debug script to check RLS policies and table permissions

-- Check if RLS is enabled on users table
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables 
WHERE tablename = 'users';

-- Check current policies on users table
SELECT 
    schemaname,
    tablename, 
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies 
WHERE tablename = 'users';

-- Check current user and auth state
SELECT 
    current_user as current_db_user,
    session_user as session_db_user,
    auth.uid() as supabase_auth_uid,
    auth.role() as supabase_auth_role;

-- Check if users table exists and in which schema
SELECT schemaname, tablename, tableowner 
FROM pg_tables 
WHERE tablename = 'users';

-- Check table permissions
SELECT 
    grantee, 
    privilege_type 
FROM information_schema.role_table_grants 
WHERE table_name = 'users'; 