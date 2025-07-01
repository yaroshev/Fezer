-- Fix admin access to user credentials (robust version)
-- This works regardless of whether credentials table is in 'api' or 'public' schema

DO $$
BEGIN
    -- Try to drop policy from api.user_credentials first
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'api' AND table_name = 'user_credentials') THEN
        DROP POLICY IF EXISTS "Users can view own credentials" ON api.user_credentials;
        
        CREATE POLICY "Users can view own credentials or admins can view all" ON api.user_credentials
        FOR SELECT 
        TO authenticated
        USING (
            auth.uid() = user_id 
            OR EXISTS (
                SELECT 1 FROM api.users 
                WHERE id = auth.uid() AND role = 'admin'
            )
        );
        
        RAISE NOTICE 'Updated credentials policy on api.user_credentials';
        
    -- Try public.user_credentials if api doesn't exist
    ELSIF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'user_credentials') THEN
        DROP POLICY IF EXISTS "Users can view own credentials" ON public.user_credentials;
        
        CREATE POLICY "Users can view own credentials or admins can view all" ON public.user_credentials
        FOR SELECT 
        TO authenticated
        USING (
            auth.uid() = user_id 
            OR EXISTS (
                SELECT 1 FROM public.users 
                WHERE id = auth.uid() AND role = 'admin'
            )
        );
        
        RAISE NOTICE 'Updated credentials policy on public.user_credentials';
    ELSE
        RAISE NOTICE 'No user_credentials table found in api or public schema';
    END IF;
    
    -- Update storage policy for credentials bucket
    IF EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'credentials') THEN
        DROP POLICY IF EXISTS "Users can view own credential files" ON storage.objects;
        
        CREATE POLICY "Users can view own credential files or admins can view all" ON storage.objects
        FOR SELECT TO authenticated
        USING (
            bucket_id = 'credentials' AND (
                -- Users can view their own files
                auth.uid()::text = split_part(name, '/', 1)
                OR 
                -- Admin users can view all credential files
                EXISTS (
                    SELECT 1 FROM api.users 
                    WHERE id = auth.uid() AND role = 'admin'
                )
                OR
                -- Fallback to public.users if api.users doesn't exist
                EXISTS (
                    SELECT 1 FROM public.users 
                    WHERE id = auth.uid() AND role = 'admin'
                )
            )
        );
        
        RAISE NOTICE 'Updated storage policy for credentials bucket';
    ELSE
        RAISE NOTICE 'No credentials bucket found';
    END IF;
    
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error occurred: %', SQLERRM;
END $$; 