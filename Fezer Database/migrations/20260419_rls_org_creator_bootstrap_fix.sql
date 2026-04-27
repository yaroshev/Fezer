-- Fix: orgm_insert_creator_bootstrap used EXISTS (SELECT ... FROM api.org), but org_select
-- only exposes orgs in api.my_org_ids() (from org_member). Before the first org_member row,
-- the creator cannot see their own org — EXISTS is false and INSERT still fails.
--
-- 1) SECURITY DEFINER helper (reads api.org without RLS blocking the bootstrap check).
-- 2) org_select: also allow rows where created_by = auth.uid() (client can load org after insert).

CREATE OR REPLACE FUNCTION api.is_org_created_by_me(p_org_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
  SELECT EXISTS (
    SELECT 1 FROM api.org o
    WHERE o.id = p_org_id AND o.created_by = auth.uid()
  );
$$;

REVOKE ALL ON FUNCTION api.is_org_created_by_me(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION api.is_org_created_by_me(uuid) TO authenticated;

DROP POLICY IF EXISTS orgm_insert_creator_bootstrap ON api.org_member;

CREATE POLICY orgm_insert_creator_bootstrap ON api.org_member
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND role = 'owner'
    AND api.is_org_created_by_me(org_id)
  );

DROP POLICY IF EXISTS org_select ON api.org;

CREATE POLICY org_select ON api.org
  FOR SELECT TO authenticated
  USING (
    id = ANY(api.my_org_ids())
    OR created_by = auth.uid()
  );
