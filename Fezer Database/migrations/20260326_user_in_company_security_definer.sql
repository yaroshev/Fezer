-- Break RLS circular dependency: company_members_select and companies_select call
-- api.user_in_company(), which must read api.company_members without re-entering those policies.
-- Without SECURITY DEFINER, location/project/company policies that depend on user_in_company
-- often see zero rows from the client (PostgREST) even though postgres role sees data in SQL Editor.
--
-- Also ensures api schema is usable by PostgREST roles (fixes "API DISABLED" / schema usage issues).

-- -----------------------------------------------------------------------------
-- 1. Schema usage (PostgREST / Data API)
-- -----------------------------------------------------------------------------
GRANT USAGE ON SCHEMA api TO anon, authenticated, service_role;

-- -----------------------------------------------------------------------------
-- 2. user_in_company: SECURITY DEFINER + fixed search_path
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION api.user_in_company(cid uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = 'api', 'pg_catalog'
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM api.company_members m
    WHERE m.company_id = cid
      AND m.user_id = auth.uid()
  );
$$;

ALTER FUNCTION api.user_in_company(uuid) OWNER TO postgres;

REVOKE ALL ON FUNCTION api.user_in_company(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION api.user_in_company(uuid) TO authenticated, service_role;

COMMENT ON FUNCTION api.user_in_company(uuid) IS
  'True if auth.uid() is a row in api.company_members for cid. SECURITY DEFINER so RLS on company_members/companies does not recurse.';

-- -----------------------------------------------------------------------------
-- 3. View used by iOS LocationService.fetchLocationsWithProgress
-- -----------------------------------------------------------------------------
GRANT SELECT ON api.locations_with_progress TO authenticated, service_role;
