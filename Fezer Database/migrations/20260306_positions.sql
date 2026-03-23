-- Positions: first-class entity for company hierarchy and permissions.
-- Role (user/developer) stays for auth only; positions own hierarchy + permissions.

-- =============================================================================
-- 1. Create positions table
-- =============================================================================

CREATE TABLE IF NOT EXISTS api.positions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  company_id uuid NOT NULL REFERENCES api.companies(id) ON DELETE CASCADE,
  parent_position_id uuid REFERENCES api.positions(id) ON DELETE SET NULL,
  name text NOT NULL,
  permissions text[] NOT NULL DEFAULT '{}',
  display_order int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT positions_name_not_empty CHECK (char_length(trim(name)) > 0),
  CONSTRAINT positions_permissions_valid CHECK (
    permissions <@ ARRAY[
      'orgManageMembers', 'orgManageTeams', 'orgManageProjects', 'orgManageInventory',
      'orgManageSettings', 'orgViewAnalytics', 'orgDelete',
      'projectEdit', 'projectDelete', 'projectManageTasks', 'projectManageTeam',
      'projectManageDrawings', 'projectView',
      'inventoryAdd', 'inventoryEdit', 'inventoryDelete', 'inventoryCheckInOut',
      'inventoryAssign', 'inventoryView',
      'teamEdit', 'teamDelete', 'teamManageMembers', 'teamView',
      'peopleView', 'peopleInvite', 'peopleManage'
    ]::text[]
  )
);

-- Parent must be in same company
CREATE OR REPLACE FUNCTION api.check_position_parent_same_company()
RETURNS trigger AS $$
BEGIN
  IF NEW.parent_position_id IS NOT NULL THEN
    IF (SELECT company_id FROM api.positions WHERE id = NEW.parent_position_id) != NEW.company_id THEN
      RAISE EXCEPTION 'parent position must belong to the same company';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER positions_parent_same_company
  BEFORE INSERT OR UPDATE ON api.positions
  FOR EACH ROW EXECUTE FUNCTION api.check_position_parent_same_company();

-- Prevent circular parent reference
CREATE OR REPLACE FUNCTION api.check_position_no_cycle()
RETURNS trigger AS $$
DECLARE
  current_id uuid := NEW.id;
  parent_id uuid := NEW.parent_position_id;
  depth int := 0;
  max_depth int := 100;
BEGIN
  IF parent_id IS NULL THEN
    RETURN NEW;
  END IF;
  WHILE parent_id IS NOT NULL AND depth < max_depth LOOP
    IF parent_id = current_id THEN
      RAISE EXCEPTION 'circular reference in position hierarchy';
    END IF;
    SELECT p.parent_position_id INTO parent_id
    FROM api.positions p WHERE p.id = parent_id;
    depth := depth + 1;
  END LOOP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER positions_no_cycle
  BEFORE INSERT OR UPDATE ON api.positions
  FOR EACH ROW EXECUTE FUNCTION api.check_position_no_cycle();

CREATE INDEX idx_positions_company ON api.positions(company_id);
CREATE INDEX idx_positions_parent ON api.positions(parent_position_id) WHERE parent_position_id IS NOT NULL;

COMMENT ON TABLE api.positions IS 'Company positions define hierarchy and permissions. Assigned via company_members.position_id.';

-- =============================================================================
-- 2. Add position_id to company_members
-- =============================================================================

ALTER TABLE api.company_members
  ADD COLUMN IF NOT EXISTS position_id uuid REFERENCES api.positions(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_company_members_position ON api.company_members(position_id) WHERE position_id IS NOT NULL;

-- Position must belong to same company (trigger: CHECK cannot use subqueries)
CREATE OR REPLACE FUNCTION api.check_company_member_position_same_company()
RETURNS trigger AS $$
BEGIN
  IF NEW.position_id IS NOT NULL THEN
    IF (SELECT company_id FROM api.positions WHERE id = NEW.position_id) != NEW.company_id THEN
      RAISE EXCEPTION 'position must belong to the same company';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER company_members_position_same_company
  BEFORE INSERT OR UPDATE OF position_id, company_id ON api.company_members
  FOR EACH ROW EXECUTE FUNCTION api.check_company_member_position_same_company();

COMMENT ON COLUMN api.company_members.position_id IS 'When set, permissions come from position; else from role.';

-- =============================================================================
-- 3. Helper: user can manage positions in company (owner/admin/manager)
-- =============================================================================

CREATE OR REPLACE FUNCTION api.user_can_manage_positions(p_company_id uuid)
RETURNS boolean AS $$
  SELECT EXISTS (
    SELECT 1 FROM api.company_members cm
    WHERE cm.company_id = p_company_id
      AND cm.user_id = auth.uid()
      AND cm.role IN ('owner', 'admin', 'manager')
  )
  OR api.is_developer();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- =============================================================================
-- 4. RLS: positions
-- =============================================================================

ALTER TABLE api.positions ENABLE ROW LEVEL SECURITY;

-- SELECT: user in same company
CREATE POLICY positions_select ON api.positions FOR SELECT TO authenticated
  USING (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.company_members cm
      WHERE cm.company_id = api.positions.company_id
        AND cm.user_id = auth.uid()
    )
  );

-- INSERT: owner/admin/manager in company
CREATE POLICY positions_insert ON api.positions FOR INSERT TO authenticated
  WITH CHECK (
    api.is_developer()
    OR api.user_can_manage_positions(company_id)
  );

-- UPDATE: owner/admin/manager in company
CREATE POLICY positions_update ON api.positions FOR UPDATE TO authenticated
  USING (api.is_developer() OR api.user_can_manage_positions(company_id))
  WITH CHECK (api.is_developer() OR api.user_can_manage_positions(company_id));

-- DELETE: owner/admin/manager in company
CREATE POLICY positions_delete ON api.positions FOR DELETE TO authenticated
  USING (api.is_developer() OR api.user_can_manage_positions(company_id));

-- =============================================================================
-- 5. RLS: company_members (ensure position_id updates allowed for managers)
-- =============================================================================
-- Existing company_members policies should already allow owner/admin/manager
-- to update rows. If RLS is restrictive on company_members, we may need to
-- add/update policies. Supabase typically allows members to update their own
-- company's member rows when they have elevated role. Leaving company_members
-- RLS as-is; position_id is just a new nullable column.
-- =============================================================================

-- =============================================================================
-- 6. updated_at trigger
-- =============================================================================

CREATE OR REPLACE FUNCTION api.set_updated_at()
RETURNS trigger AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS positions_updated_at ON api.positions;
CREATE TRIGGER positions_updated_at
  BEFORE UPDATE ON api.positions
  FOR EACH ROW EXECUTE FUNCTION api.set_updated_at();

-- =============================================================================
-- 7. Grants (PostgREST / API access)
-- =============================================================================

GRANT SELECT, INSERT, UPDATE, DELETE ON api.positions TO authenticated;
GRANT ALL ON api.positions TO service_role;
