-- Create notifications table and fix constraints
-- This addresses the missing notifications table and constraint issues

-- Create notifications table in public schema first
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    type TEXT NOT NULL CHECK (type IN (
        'swap_request',
        'swap_response', 
        'tool_reminder',
        'system_alert',
        'access_request'
    )),
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    read BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Enable RLS
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- Create RLS policies
CREATE POLICY "Users can view own notifications" ON public.notifications
    FOR SELECT
    TO authenticated
    USING (user_id = auth.uid());

CREATE POLICY "Users can update own notifications" ON public.notifications
    FOR UPDATE
    TO authenticated
    USING (user_id = auth.uid());

-- Create api schema view for backward compatibility
CREATE OR REPLACE VIEW api.notifications AS SELECT * FROM public.notifications;

-- Grant permissions
GRANT ALL ON TABLE public.notifications TO authenticated, anon, service_role;
GRANT ALL ON api.notifications TO authenticated, anon, service_role;

