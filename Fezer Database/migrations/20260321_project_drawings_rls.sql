-- Fix project_drawings RLS: allow authenticated users to insert when they have project access.
-- Root cause: insert.self policy was too restrictive; also ensure GRANTs exist for API access.
--
-- Project access: personal project (created_by = auth.uid) or company project (user_in_company).

-- =============================================================================
-- 1. Grant API access (fixes "API DISABLED" if no grants exist)
-- =============================================================================
GRANT SELECT, INSERT, UPDATE, DELETE ON api.project_drawings TO authenticated;
GRANT ALL ON api.project_drawings TO service_role;

-- =============================================================================
-- 2. Replace INSERT policy
-- =============================================================================
DROP POLICY IF EXISTS "project_drawings.insert.self" ON api.project_drawings;

CREATE POLICY project_drawings_insert ON api.project_drawings
  FOR INSERT TO authenticated
  WITH CHECK (
    uploaded_by = auth.uid()
    AND (
      api.is_developer()
      OR EXISTS (
        SELECT 1 FROM api.projects p
        WHERE p.id = project_id
          AND (
            (p.company_id IS NULL AND p.created_by = auth.uid())
            OR (p.company_id IS NOT NULL AND api.user_in_company(p.company_id))
          )
      )
    )
  );

-- =============================================================================
-- 3. Ensure SELECT policy allows project members to read
-- =============================================================================
DROP POLICY IF EXISTS "project_drawings.select.all" ON api.project_drawings;

CREATE POLICY project_drawings_select ON api.project_drawings
  FOR SELECT TO authenticated
  USING (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.projects p
      WHERE p.id = project_id
        AND (
          (p.company_id IS NULL AND p.created_by = auth.uid())
          OR (p.company_id IS NOT NULL AND api.user_in_company(p.company_id))
        )
    )
  );

-- =============================================================================
-- 4. Replace UPDATE policy (owner = uploader)
-- =============================================================================
DROP POLICY IF EXISTS "project_drawings.update.owner" ON api.project_drawings;

CREATE POLICY project_drawings_update ON api.project_drawings
  FOR UPDATE TO authenticated
  USING (
    uploaded_by = auth.uid()
    AND (
      api.is_developer()
      OR EXISTS (
        SELECT 1 FROM api.projects p
        WHERE p.id = project_id
          AND (
            (p.company_id IS NULL AND p.created_by = auth.uid())
            OR (p.company_id IS NOT NULL AND api.user_in_company(p.company_id))
          )
      )
    )
  )
  WITH CHECK (
    uploaded_by = auth.uid()
    AND (
      api.is_developer()
      OR EXISTS (
        SELECT 1 FROM api.projects p
        WHERE p.id = project_id
          AND (
            (p.company_id IS NULL AND p.created_by = auth.uid())
            OR (p.company_id IS NOT NULL AND api.user_in_company(p.company_id))
          )
      )
    )
  );

-- =============================================================================
-- 5. Replace DELETE policy (owner = uploader)
-- =============================================================================
DROP POLICY IF EXISTS "project_drawings.delete.owner" ON api.project_drawings;

CREATE POLICY project_drawings_delete ON api.project_drawings
  FOR DELETE TO authenticated
  USING (
    uploaded_by = auth.uid()
    AND (
      api.is_developer()
      OR EXISTS (
        SELECT 1 FROM api.projects p
        WHERE p.id = project_id
          AND (
            (p.company_id IS NULL AND p.created_by = auth.uid())
            OR (p.company_id IS NOT NULL AND api.user_in_company(p.company_id))
          )
      )
    )
  );
