-- Add phase_id column to project_drawings table
-- This links drawings to specific project phases for organization

-- Add phase_id column with foreign key reference
ALTER TABLE api.project_drawings 
ADD COLUMN phase_id UUID REFERENCES api.project_phases(id) ON DELETE SET NULL;

-- Create index for better performance on phase queries
CREATE INDEX IF NOT EXISTS idx_project_drawings_phase_id 
ON api.project_drawings(phase_id);

-- Add comment for documentation
COMMENT ON COLUMN api.project_drawings.phase_id IS 'Optional foreign key reference to project phase for organizing drawings';

-- Success notification
DO $$
BEGIN
    RAISE NOTICE '==========================================';
    RAISE NOTICE 'PHASE ID ADDED TO PROJECT DRAWINGS';
    RAISE NOTICE '==========================================';
    RAISE NOTICE '✅ phase_id column added to project_drawings table';
    RAISE NOTICE '✅ Foreign key constraint to project_phases created';
    RAISE NOTICE '✅ Index created for performance';
    RAISE NOTICE '✅ Drawings can now be organized by phase';
    RAISE NOTICE '==========================================';
END $$; 