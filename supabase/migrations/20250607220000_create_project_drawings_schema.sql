-- Create project_drawings table in api schema
CREATE TABLE api.project_drawings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    project_id UUID NOT NULL REFERENCES api.projects(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    file_path VARCHAR(500) NOT NULL, -- Path in Supabase storage
    file_name VARCHAR(255) NOT NULL,
    file_size BIGINT NOT NULL,
    file_type VARCHAR(50) NOT NULL, -- pdf, jpg, png, etc.
    uploaded_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT TRUE
);

-- Create drawing_annotations table for future annotations in api schema
CREATE TABLE api.drawing_annotations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    drawing_id UUID NOT NULL REFERENCES api.project_drawings(id) ON DELETE CASCADE,
    annotation_data JSONB NOT NULL, -- Store annotation coordinates, text, etc.
    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for better performance
CREATE INDEX idx_project_drawings_project_id ON api.project_drawings(project_id);
CREATE INDEX idx_project_drawings_uploaded_by ON api.project_drawings(uploaded_by);
CREATE INDEX idx_project_drawings_created_at ON api.project_drawings(created_at DESC);
CREATE INDEX idx_drawing_annotations_drawing_id ON api.drawing_annotations(drawing_id);
CREATE INDEX idx_drawing_annotations_created_by ON api.drawing_annotations(created_by);

-- Create updated_at trigger function if it doesn't exist
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Create triggers for updated_at
CREATE TRIGGER update_project_drawings_updated_at 
    BEFORE UPDATE ON api.project_drawings 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_drawing_annotations_updated_at 
    BEFORE UPDATE ON api.drawing_annotations 
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Create storage bucket for drawings (if not exists)
INSERT INTO storage.buckets (id, name, public) 
VALUES ('project-drawings', 'project-drawings', false)
ON CONFLICT (id) DO NOTHING;

-- Grant comprehensive permissions to all roles
GRANT ALL ON TABLE api.project_drawings TO authenticated, anon, service_role;
GRANT ALL ON TABLE api.drawing_annotations TO authenticated, anon, service_role;

-- Disable RLS for simplicity (following existing pattern)
ALTER TABLE api.project_drawings DISABLE ROW LEVEL SECURITY;
ALTER TABLE api.drawing_annotations DISABLE ROW LEVEL SECURITY;

-- Storage policies for project-drawings bucket
-- Allow authenticated users to upload drawings
CREATE POLICY "Authenticated users can upload drawings" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'project-drawings');

-- Allow authenticated users to view drawings
CREATE POLICY "Authenticated users can view drawings" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'project-drawings');

-- Allow authenticated users to update drawings
CREATE POLICY "Authenticated users can update drawings" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'project-drawings');

-- Allow authenticated users to delete drawings
CREATE POLICY "Authenticated users can delete drawings" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'project-drawings');

-- Add helpful comments
COMMENT ON TABLE api.project_drawings IS 'Stores project technical drawings and blueprints';
COMMENT ON TABLE api.drawing_annotations IS 'Stores annotations on project drawings';
COMMENT ON COLUMN api.project_drawings.file_path IS 'Path to the file in Supabase storage bucket';
COMMENT ON COLUMN api.project_drawings.file_type IS 'MIME type or file extension of the drawing';
COMMENT ON COLUMN api.drawing_annotations.annotation_data IS 'JSON data containing annotation coordinates, text, and metadata';

-- Success notification
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'PROJECT DRAWINGS SCHEMA CREATED SUCCESSFULLY';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ project_drawings table created in api schema';
    RAISE NOTICE '✅ drawing_annotations table created in api schema';
    RAISE NOTICE '✅ Storage bucket "project-drawings" configured';
    RAISE NOTICE '✅ All permissions granted';
    RAISE NOTICE '✅ Drawing upload functionality ready to use';
    RAISE NOTICE '==========================================';
END $$; 