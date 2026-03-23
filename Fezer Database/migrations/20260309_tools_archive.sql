-- Tools archive: soft delete with reason instead of hard delete.
-- archived_at IS NOT NULL = archived (excluded from main list).
-- archive_reason: 'lost' | 'damaged' | 'other'
-- is_archived: generated boolean for simple .eq() filtering (Supabase Swift client)

ALTER TABLE api.tools
  ADD COLUMN IF NOT EXISTS archived_at timestamptz,
  ADD COLUMN IF NOT EXISTS archived_reason text;

-- Generated column for reliable filtering via .eq("is_archived", value: true/false)
ALTER TABLE api.tools
  ADD COLUMN IF NOT EXISTS is_archived boolean GENERATED ALWAYS AS (archived_at IS NOT NULL) STORED;

CREATE INDEX IF NOT EXISTS idx_tools_archived_at ON api.tools(archived_at) WHERE archived_at IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_tools_is_archived ON api.tools(is_archived);

COMMENT ON COLUMN api.tools.archived_at IS 'When set, tool is archived (soft deleted). Excluded from main inventory.';
COMMENT ON COLUMN api.tools.archived_reason IS 'Reason for archiving: lost, damaged, other.';
