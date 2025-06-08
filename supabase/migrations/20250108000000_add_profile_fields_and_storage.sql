-- Add profile fields and set up storage for profile images
-- Migration: Add profile support with avatar upload

-- ========================================
-- PART 1: ADD PROFILE FIELDS TO USERS TABLE
-- ========================================

ALTER TABLE api.users ADD COLUMN IF NOT EXISTS phone_number VARCHAR(20);
ALTER TABLE api.users ADD COLUMN IF NOT EXISTS avatar_url TEXT;
ALTER TABLE api.users ADD COLUMN IF NOT EXISTS date_of_birth DATE;
ALTER TABLE api.users ADD COLUMN IF NOT EXISTS bio TEXT;
ALTER TABLE api.users ADD COLUMN IF NOT EXISTS department VARCHAR(100);
ALTER TABLE api.users ADD COLUMN IF NOT EXISTS position VARCHAR(100);

-- ========================================
-- PART 2: CREATE STORAGE BUCKET FOR AVATARS
-- ========================================

-- Create the avatars bucket if it doesn't exist
INSERT INTO storage.buckets (id, name, public)
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO NOTHING;

-- ========================================
-- PART 3: SET UP RLS POLICIES FOR AVATARS BUCKET
-- ========================================

-- Policy 1: Allow authenticated users to view all avatars (public access)
CREATE POLICY "Public avatar access" ON storage.objects
FOR SELECT
TO public
USING (bucket_id = 'avatars');

-- Policy 2: Allow authenticated users to upload their own avatar
CREATE POLICY "User can upload own avatar" ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'avatars' 
    AND auth.uid()::text = (storage.foldername(name))[1]
);

-- Policy 3: Allow authenticated users to update their own avatar
CREATE POLICY "User can update own avatar" ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'avatars' 
    AND auth.uid()::text = (storage.foldername(name))[1]
);

-- Policy 4: Allow authenticated users to delete their own avatar
CREATE POLICY "User can delete own avatar" ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'avatars' 
    AND auth.uid()::text = (storage.foldername(name))[1]
);

-- ========================================
-- PART 4: CREATE INDEXES FOR PERFORMANCE
-- ========================================

CREATE INDEX IF NOT EXISTS idx_users_phone_number ON api.users(phone_number);
CREATE INDEX IF NOT EXISTS idx_users_department ON api.users(department);
CREATE INDEX IF NOT EXISTS idx_users_position ON api.users(position);

-- ========================================
-- PART 5: GRANT PERMISSIONS (maintain existing pattern)
-- ========================================

-- Grant all permissions to roles (matching existing pattern)
GRANT ALL ON TABLE api.users TO authenticated, anon, service_role;

-- ========================================
-- PART 6: CREATE FUNCTION TO GET AVATAR URL
-- ========================================

CREATE OR REPLACE FUNCTION get_avatar_url(user_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    avatar_path TEXT;
BEGIN
    -- Get the avatar_url from the user record
    SELECT avatar_url INTO avatar_path
    FROM api.users
    WHERE id = user_id;
    
    -- If avatar_url exists, return the full public URL
    IF avatar_path IS NOT NULL THEN
        RETURN 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/avatars/' || avatar_path;
    ELSE
        RETURN NULL;
    END IF;
END;
$$;

-- ========================================
-- PART 7: CREATE FUNCTION TO UPDATE AVATAR
-- ========================================

CREATE OR REPLACE FUNCTION update_user_avatar(user_id UUID, new_avatar_path TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    -- Update the user's avatar_url
    UPDATE api.users
    SET avatar_url = new_avatar_path,
        updated_at = NOW()
    WHERE id = user_id;
    
    -- Return true if update was successful
    RETURN FOUND;
END;
$$;

-- Final confirmation
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'PROFILE FIELDS AND STORAGE MIGRATION COMPLETED';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ Profile fields added to users table';
    RAISE NOTICE '✅ Avatars storage bucket created';
    RAISE NOTICE '✅ Storage policies configured';
    RAISE NOTICE '✅ Performance indexes created';
    RAISE NOTICE '✅ Helper functions created';
    RAISE NOTICE '✅ Profile functionality ready';
    RAISE NOTICE '==========================================';
END $$; 