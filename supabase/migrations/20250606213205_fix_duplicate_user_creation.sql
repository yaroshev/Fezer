-- Investigate and fix duplicate user creation issue
-- Error: "duplicate key value violates unique constraint users_pkey"

-- First, let's see what users exist in the table
DO $$
DECLARE
    user_count INTEGER;
    duplicate_email_count INTEGER;
BEGIN
    -- Count total users
    SELECT COUNT(*) INTO user_count FROM api.users;
    RAISE NOTICE 'Total users in database: %', user_count;
    
    -- Check for the specific email that's causing issues
    SELECT COUNT(*) INTO duplicate_email_count 
    FROM api.users 
    WHERE email = 'yaroshev@icloud.com';
    
    RAISE NOTICE 'Users with email yaroshev@icloud.com: %', duplicate_email_count;
    
    -- If there are existing users with this email, show their details
    IF duplicate_email_count > 0 THEN
        RAISE NOTICE 'Found existing user(s) with this email - this explains the duplicate key error';
    END IF;
END $$;

-- Show existing users (first 5 for debugging)
SELECT id, email, first_name, last_name, role, created_at 
FROM api.users 
ORDER BY created_at DESC 
LIMIT 5;

-- Check if there's already a user with the email from the access request
SELECT id, email, first_name, last_name, role, created_at 
FROM api.users 
WHERE email = 'yaroshev@icloud.com';

