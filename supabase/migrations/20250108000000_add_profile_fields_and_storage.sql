-- Add profile fields and set up storage for profile images
-- Migration: Add profile support with avatar upload

-- ========================================
-- PART 1: CREATE PROFILES TABLE (separate from auth.users)
-- ========================================

CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    phone_number VARCHAR(20),
    avatar_url TEXT,
    date_of_birth DATE,
    bio TEXT,
    department VARCHAR(100),
    position VARCHAR(100),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS on profiles
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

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

CREATE INDEX IF NOT EXISTS idx_profiles_phone_number ON public.profiles(phone_number);
CREATE INDEX IF NOT EXISTS idx_profiles_department ON public.profiles(department);
CREATE INDEX IF NOT EXISTS idx_profiles_position ON public.profiles(position);

-- ========================================
-- PART 5: CREATE RLS POLICIES FOR PROFILES
-- ========================================

-- Policy 1: Users can view their own profile
CREATE POLICY "Users can view own profile" ON public.profiles
FOR SELECT
TO authenticated
USING (auth.uid() = id);

-- Policy 2: Users can insert their own profile
CREATE POLICY "Users can create own profile" ON public.profiles
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = id);

-- Policy 3: Users can update their own profile
CREATE POLICY "Users can update own profile" ON public.profiles
FOR UPDATE
TO authenticated
USING (auth.uid() = id);

-- Grant permissions to roles
GRANT ALL ON TABLE public.profiles TO authenticated, anon, service_role;

-- ========================================
-- PART 6: CREATE TRIGGER FOR AUTO PROFILE CREATION
-- ========================================

-- Function to create profile when user signs up
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id)
  VALUES (NEW.id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to automatically create profile for new users
CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ========================================
-- PART 7: CREATE FUNCTION TO GET AVATAR URL
-- ========================================

CREATE OR REPLACE FUNCTION get_avatar_url(user_id UUID)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    avatar_path TEXT;
BEGIN
    -- Get the avatar_url from the profiles table
    SELECT avatar_url INTO avatar_path
    FROM public.profiles
    WHERE id = user_id;
    
    -- If avatar_url exists, return the full public URL (using local URL for development)
    IF avatar_path IS NOT NULL THEN
        RETURN 'http://127.0.0.1:54321/storage/v1/object/public/avatars/' || avatar_path;
    ELSE
        RETURN NULL;
    END IF;
END;
$$;

-- ========================================
-- PART 8: CREATE FUNCTION TO UPDATE AVATAR
-- ========================================

CREATE OR REPLACE FUNCTION update_user_avatar(user_id UUID, new_avatar_path TEXT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    -- Update the user's avatar_url in profiles table
    UPDATE public.profiles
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