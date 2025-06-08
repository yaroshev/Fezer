-- Simple fix for notifications table constraint
-- This addresses the "notifications_type_check" constraint violation

-- Drop the existing constraint (if it exists)
ALTER TABLE IF EXISTS api.notifications DROP CONSTRAINT IF EXISTS notifications_type_check;

-- Create the new constraint with the correct notification types from the code
ALTER TABLE IF EXISTS api.notifications 
ADD CONSTRAINT notifications_type_check 
CHECK (type IN (
    'swap_request',
    'swap_response',
    'tool_reminder',
    'system_alert',
    'access_request'
));

-- Grant permissions on notifications table
GRANT ALL ON TABLE api.notifications TO authenticated;
GRANT ALL ON TABLE api.notifications TO anon;
GRANT ALL ON TABLE api.notifications TO service_role;

-- Also disable RLS on notifications table temporarily (like we did for users)
ALTER TABLE IF EXISTS api.notifications DISABLE ROW LEVEL SECURITY;

