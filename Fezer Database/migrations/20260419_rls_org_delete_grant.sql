-- Deleting a company = DELETE on api.org. Previously:
-- 1) RLS had no FOR DELETE policy on api.org (only select/insert/update).
-- 2) v2 grants did not include DELETE on api.org for authenticated.
-- PostgREST returns 401/403 or RLS violation when either is missing.

GRANT DELETE ON api.org TO authenticated;

CREATE POLICY org_delete ON api.org
  FOR DELETE TO authenticated
  USING (api.my_org_role(id) IN ('owner', 'admin'));
