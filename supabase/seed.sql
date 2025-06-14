-- Seed data for MFC (Tool Tracking App)
-- This file is run after migrations during `supabase db reset`

-- Simple seed data - just add a test user to public.users
INSERT INTO public.users (email, full_name, role, status) VALUES
    ('admin@mfc.local', 'Admin User', 'admin', 'active')
ON CONFLICT (email) DO NOTHING;

-- Add some test data (uncomment and modify as needed)
/*
-- Example: Insert test tools
INSERT INTO tools (name, category, qr_code, status, location) VALUES
  ('Hammer', 'Hand Tools', 'TOOL001', 'available', 'Workshop A'),
  ('Drill', 'Power Tools', 'TOOL002', 'available', 'Workshop B'),
  ('Wrench Set', 'Hand Tools', 'TOOL003', 'checked_out', 'With User');

-- Example: Insert test projects
INSERT INTO projects (name, description, status, start_date) VALUES
  ('Kitchen Renovation', 'Complete kitchen makeover', 'active', now()),
  ('Office Setup', 'Setup new office space', 'planning', now());
*/

-- Enable RLS policies (these should be in migrations, but ensuring they're enabled)
-- ALTER TABLE IF EXISTS tools ENABLE ROW LEVEL SECURITY;
-- ALTER TABLE IF EXISTS projects ENABLE ROW LEVEL SECURITY;
-- ALTER TABLE IF EXISTS users ENABLE ROW LEVEL SECURITY;

-- Refresh schema cache
NOTIFY pgrst, 'reload schema'; 