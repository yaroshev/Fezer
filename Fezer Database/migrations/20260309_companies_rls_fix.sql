-- Fix RLS leakage on companies and company_members.
-- Root cause: companies_select and company_members_select had USING (true),
-- allowing any user to see all companies and members.
--
-- New policy: user can see a company only if they created it, are a member,
-- or have a pending join request (for "My requests" display).
-- Developers bypass via api.is_developer().

-- =============================================================================
-- 1. companies: replace permissive SELECT

DROP POLICY IF EXISTS companies_select ON api.companies;

CREATE POLICY companies_select ON api.companies
  FOR SELECT TO authenticated
  USING (
    api.user_in_company(id)
    OR api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.company_join_requests cjr
      WHERE cjr.company_id = api.companies.id
        AND cjr.user_id = auth.uid()
        AND cjr.status = 'pending'
    )
  );

-- =============================================================================
-- 2. company_members: replace permissive SELECT

DROP POLICY IF EXISTS company_members_select ON api.company_members;

CREATE POLICY company_members_select ON api.company_members
  FOR SELECT TO authenticated
  USING (
    api.user_in_company(company_id) OR api.is_developer()
  );

-- =============================================================================
-- 3. Optional: force RLS on companies (match company_members)
--    Ensures table owner cannot bypass RLS.

ALTER TABLE api.companies FORCE ROW LEVEL SECURITY;

-- =============================================================================
-- 4. tool_categories: enable API access + relax SELECT for shared-tool users
--    When tools are shared via tool_access_grants, users see tools but not
--    categories because tool_categories_select was too strict. Allow users
--    with tool grants to see categories for tools they can access.
-- =============================================================================

-- Grant API access (fixes "API DISABLED" if no grants exist)
GRANT SELECT, INSERT, UPDATE, DELETE ON api.tool_categories TO authenticated;

-- Replace tool_categories_select to allow shared-tool users
DROP POLICY IF EXISTS tool_categories_select ON api.tool_categories;

CREATE POLICY tool_categories_select ON api.tool_categories
  FOR SELECT TO authenticated
  USING (
    api.is_developer()
    OR api.user_in_company(company_id)
    OR api.tool_categories.company_id IS NULL  -- global categories
    OR EXISTS (
      SELECT 1 FROM api.tools t
      JOIN api.tool_access_grants tag ON tag.tool_id = t.id
      WHERE t.category_id = api.tool_categories.id
        AND tag.granted_to = auth.uid()
        AND tag.revoked_at IS NULL
        AND (tag.expires_at IS NULL OR tag.expires_at > now())
    )
  );
