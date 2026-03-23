-- Locations: hierarchical location tree for projects.
-- site → building → level → unit → room → asset (or any custom depth).
-- Tasks attach to locations via location_id FK.
-- Each location can pin to a project drawing for spatial navigation.
-- Progress rolls up through parent locations via a view.
--
-- Idempotent: safe to re-run.

-- ============================================================
-- 1. Location type enum
-- ============================================================
DO $$ BEGIN
  CREATE TYPE api.location_type AS ENUM (
    'site', 'building', 'level', 'unit', 'room', 'asset', 'zone', 'area'
  );
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ============================================================
-- 2. Locations table
-- ============================================================
CREATE TABLE IF NOT EXISTS api.locations (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id      uuid NOT NULL REFERENCES api.projects(id) ON DELETE CASCADE,
  company_id      uuid NOT NULL REFERENCES api.companies(id) ON DELETE CASCADE,
  parent_location_id uuid REFERENCES api.locations(id) ON DELETE CASCADE,

  name            text NOT NULL,
  code            text,
  location_type   api.location_type NOT NULL DEFAULT 'zone',
  sort_order      int NOT NULL DEFAULT 0,

  drawing_id      uuid REFERENCES api.project_drawings(id) ON DELETE SET NULL,
  geometry_x      double precision,
  geometry_y      double precision,
  geometry_type   text,
  geometry_data   jsonb,

  metadata        jsonb,
  is_active       boolean NOT NULL DEFAULT true,
  created_by      uuid NOT NULL REFERENCES api.users(id) ON DELETE SET NULL,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT locations_name_not_empty CHECK (char_length(trim(name)) > 0)
);

-- Parent must be in same project
CREATE OR REPLACE FUNCTION api.check_location_parent_same_project()
RETURNS trigger AS $$
BEGIN
  IF NEW.parent_location_id IS NOT NULL THEN
    IF (SELECT project_id FROM api.locations WHERE id = NEW.parent_location_id) != NEW.project_id THEN
      RAISE EXCEPTION 'parent location must belong to the same project';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS locations_parent_same_project ON api.locations;
CREATE TRIGGER locations_parent_same_project
  BEFORE INSERT OR UPDATE ON api.locations
  FOR EACH ROW EXECUTE FUNCTION api.check_location_parent_same_project();

-- Prevent circular parent reference
CREATE OR REPLACE FUNCTION api.check_location_no_cycle()
RETURNS trigger AS $$
DECLARE
  cur uuid := NEW.id;
  par uuid := NEW.parent_location_id;
  depth int := 0;
BEGIN
  IF par IS NULL THEN RETURN NEW; END IF;
  WHILE par IS NOT NULL AND depth < 100 LOOP
    IF par = cur THEN
      RAISE EXCEPTION 'circular reference in location hierarchy';
    END IF;
    SELECT l.parent_location_id INTO par FROM api.locations l WHERE l.id = par;
    depth := depth + 1;
  END LOOP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS locations_no_cycle ON api.locations;
CREATE TRIGGER locations_no_cycle
  BEFORE INSERT OR UPDATE ON api.locations
  FOR EACH ROW EXECUTE FUNCTION api.check_location_no_cycle();

-- Indexes
CREATE INDEX IF NOT EXISTS idx_locations_project    ON api.locations(project_id);
CREATE INDEX IF NOT EXISTS idx_locations_company    ON api.locations(company_id);
CREATE INDEX IF NOT EXISTS idx_locations_parent     ON api.locations(parent_location_id) WHERE parent_location_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_locations_drawing    ON api.locations(drawing_id) WHERE drawing_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_locations_type       ON api.locations(location_type);
CREATE INDEX IF NOT EXISTS idx_locations_code       ON api.locations(project_id, code) WHERE code IS NOT NULL;

-- updated_at trigger
DROP TRIGGER IF EXISTS locations_updated_at ON api.locations;
CREATE TRIGGER locations_updated_at
  BEFORE UPDATE ON api.locations
  FOR EACH ROW EXECUTE FUNCTION api.set_updated_at();

COMMENT ON TABLE api.locations IS 'Hierarchical project location tree: site → building → level → unit → room → asset.';
COMMENT ON COLUMN api.locations.code IS 'Short display code, e.g. B1, L3, R101.';
COMMENT ON COLUMN api.locations.drawing_id IS 'Pinned project drawing for spatial reference.';
COMMENT ON COLUMN api.locations.geometry_x IS 'X position on pinned drawing (0-1 normalized).';
COMMENT ON COLUMN api.locations.geometry_y IS 'Y position on pinned drawing (0-1 normalized).';
COMMENT ON COLUMN api.locations.geometry_type IS 'point | rect | polygon.';
COMMENT ON COLUMN api.locations.geometry_data IS 'Polygon/rect vertices as JSON array of {x,y}.';

-- ============================================================
-- 3. Location drawings (maps/plans attached to a location node)
-- ============================================================
CREATE TABLE IF NOT EXISTS api.location_drawings (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  location_id     uuid NOT NULL REFERENCES api.locations(id) ON DELETE CASCADE,
  name            text NOT NULL,
  file_path       text NOT NULL,
  file_name       text NOT NULL,
  file_size       bigint NOT NULL DEFAULT 0,
  file_type       text NOT NULL DEFAULT 'image/png',
  sort_order      int NOT NULL DEFAULT 0,
  uploaded_by     uuid NOT NULL REFERENCES api.users(id) ON DELETE SET NULL,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT location_drawings_name_not_empty CHECK (char_length(trim(name)) > 0)
);

CREATE INDEX IF NOT EXISTS idx_location_drawings_location ON api.location_drawings(location_id);

DROP TRIGGER IF EXISTS location_drawings_updated_at ON api.location_drawings;
CREATE TRIGGER location_drawings_updated_at
  BEFORE UPDATE ON api.location_drawings
  FOR EACH ROW EXECUTE FUNCTION api.set_updated_at();

COMMENT ON TABLE api.location_drawings IS 'Drawings/floor plans attached to a location node for spatial task placement.';

-- ============================================================
-- 4. Add location_id to tasks
-- ============================================================
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'api'
      AND table_name = 'tasks'
      AND column_name = 'location_id'
  ) THEN
    ALTER TABLE api.tasks
    ADD COLUMN location_id uuid REFERENCES api.locations(id) ON DELETE SET NULL;

    CREATE INDEX idx_tasks_location_id ON api.tasks(location_id)
      WHERE location_id IS NOT NULL;

    COMMENT ON COLUMN api.tasks.location_id IS 'Structured location reference. Replaces free-text location field.';
  END IF;
END $$;

-- ============================================================
-- 5. Materialized path helper (breadcrumb)
-- ============================================================
CREATE OR REPLACE FUNCTION api.location_path(p_location_id uuid)
RETURNS text AS $$
  WITH RECURSIVE chain AS (
    SELECT id, parent_location_id, name, 1 AS depth
    FROM api.locations WHERE id = p_location_id
    UNION ALL
    SELECT l.id, l.parent_location_id, l.name, c.depth + 1
    FROM api.locations l JOIN chain c ON l.id = c.parent_location_id
    WHERE c.depth < 20
  )
  SELECT string_agg(name, ' > ' ORDER BY depth DESC) FROM chain;
$$ LANGUAGE sql STABLE;

COMMENT ON FUNCTION api.location_path IS 'Returns breadcrumb path: Site > Building > Level > Room.';

-- ============================================================
-- 6. Location descendants helper (all children recursively)
-- ============================================================
CREATE OR REPLACE FUNCTION api.location_descendant_ids(p_location_id uuid)
RETURNS SETOF uuid AS $$
  WITH RECURSIVE tree AS (
    SELECT id FROM api.locations WHERE parent_location_id = p_location_id
    UNION ALL
    SELECT l.id FROM api.locations l JOIN tree t ON l.parent_location_id = t.id
  )
  SELECT id FROM tree;
$$ LANGUAGE sql STABLE;

-- ============================================================
-- 7. View: locations with task progress rollup
-- ============================================================
CREATE OR REPLACE VIEW api.locations_with_progress AS
WITH RECURSIVE location_tree AS (
  SELECT id, parent_location_id, project_id, company_id,
         name, code, location_type, sort_order,
         drawing_id, geometry_x, geometry_y, geometry_type, geometry_data,
         metadata, is_active, created_by, created_at, updated_at,
         id AS root_id
  FROM api.locations
  UNION ALL
  SELECT l.id, l.parent_location_id, l.project_id, l.company_id,
         l.name, l.code, l.location_type, l.sort_order,
         l.drawing_id, l.geometry_x, l.geometry_y, l.geometry_type, l.geometry_data,
         l.metadata, l.is_active, l.created_by, l.created_at, l.updated_at,
         lt.root_id
  FROM api.locations l
  JOIN location_tree lt ON l.parent_location_id = lt.id
),
task_counts AS (
  SELECT
    lt.root_id AS location_id,
    count(t.id) FILTER (WHERE t.is_active) AS total_tasks,
    count(t.id) FILTER (WHERE t.status = 'completed' AND t.is_active) AS completed_tasks,
    count(t.id) FILTER (WHERE t.status IN ('active', 'in_progress') AND t.is_active) AS active_tasks
  FROM location_tree lt
  LEFT JOIN api.tasks t ON t.location_id = lt.id
  GROUP BY lt.root_id
),
direct_counts AS (
  SELECT
    l.id AS location_id,
    count(t.id) FILTER (WHERE t.is_active) AS direct_total,
    count(t.id) FILTER (WHERE t.status = 'completed' AND t.is_active) AS direct_completed
  FROM api.locations l
  LEFT JOIN api.tasks t ON t.location_id = l.id
  GROUP BY l.id
),
child_counts AS (
  SELECT
    l.id AS location_id,
    count(c.id) AS child_count
  FROM api.locations l
  LEFT JOIN api.locations c ON c.parent_location_id = l.id AND c.is_active
  GROUP BY l.id
)
SELECT
  l.id, l.parent_location_id, l.project_id, l.company_id,
  l.name, l.code, l.location_type::text AS location_type,
  l.sort_order,
  l.drawing_id, l.geometry_x, l.geometry_y,
  l.geometry_type, l.geometry_data,
  l.metadata, l.is_active, l.created_by,
  l.created_at, l.updated_at,
  COALESCE(tc.total_tasks, 0)::int     AS total_tasks,
  COALESCE(tc.completed_tasks, 0)::int AS completed_tasks,
  COALESCE(tc.active_tasks, 0)::int    AS active_tasks,
  COALESCE(dc.direct_total, 0)::int    AS direct_total_tasks,
  COALESCE(dc.direct_completed, 0)::int AS direct_completed_tasks,
  COALESCE(cc.child_count, 0)::int     AS child_count,
  CASE WHEN COALESCE(tc.total_tasks, 0) > 0
    THEN round(COALESCE(tc.completed_tasks, 0)::numeric / tc.total_tasks * 100, 1)
    ELSE 0
  END::numeric AS progress_percent
FROM api.locations l
LEFT JOIN task_counts tc    ON tc.location_id = l.id
LEFT JOIN direct_counts dc  ON dc.location_id = l.id
LEFT JOIN child_counts cc   ON cc.location_id = l.id;

-- ============================================================
-- 8. Recreate tasks_detailed to include location_id + location_name
-- ============================================================
DROP VIEW IF EXISTS api.shared_tasks_detailed;
DROP VIEW IF EXISTS api.tasks_detailed;

CREATE VIEW api.tasks_detailed AS
SELECT
  t.id,
  t.title,
  t.description,
  t.category_id,
  t.project_id,
  t.company_id,
  t.location_id,
  t.priority,
  t.status,
  t.assigned_to,
  t.created_by,
  t.due_date,
  t.completed_at,
  t.estimated_hours,
  t.actual_hours,
  t.progress,
  t.location,
  t.safety_requirements,
  t.materials_needed,
  t.dependencies,
  t.instructions,
  t.template_id,
  t.created_at,
  t.updated_at,
  t.is_active,
  t.layer_id,
  t.annotation_x,
  t.annotation_y,
  t.task_photo_id,
  t.assignee_can_edit,
  t.assignee_can_complete,
  t.assignee_can_leave,
  t.parent_task_id,
  tc.name   AS category_name,
  tc.color  AS category_color,
  tc.icon   AS category_icon,
  p.name    AS project_name,
  p.location AS project_location,
  co.name   AS company_name,
  loc.name  AS location_name,
  loc.code  AS location_code,
  loc.location_type::text AS location_type_name,
  api.location_path(t.location_id) AS location_path,
  (au.first_name || ' ' || au.last_name) AS assigned_full_name,
  (cu.first_name || ' ' || cu.last_name) AS creator_full_name
FROM api.tasks t
LEFT JOIN api.task_categories tc ON t.category_id = tc.id
LEFT JOIN api.projects p ON t.project_id = p.id
LEFT JOIN api.companies co ON t.company_id = co.id
LEFT JOIN api.locations loc ON t.location_id = loc.id
LEFT JOIN api.users au ON t.assigned_to = au.id
LEFT JOIN api.users cu ON t.created_by = cu.id;

CREATE VIEW api.shared_tasks_detailed AS
SELECT
  td.*,
  sc.user_id
FROM api.tasks_detailed td
JOIN api.task_collaborators sc ON sc.task_id = td.id;

-- ============================================================
-- 9. RLS: locations
-- ============================================================
ALTER TABLE api.locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE api.locations FORCE ROW LEVEL SECURITY;

-- SELECT: company member or developer
CREATE POLICY locations_select ON api.locations
  FOR SELECT TO authenticated
  USING (
    api.is_developer()
    OR api.user_in_company(company_id)
  );

-- INSERT: company member
CREATE POLICY locations_insert ON api.locations
  FOR INSERT TO authenticated
  WITH CHECK (
    api.is_developer()
    OR api.user_in_company(company_id)
  );

-- UPDATE: company member
CREATE POLICY locations_update ON api.locations
  FOR UPDATE TO authenticated
  USING  (api.is_developer() OR api.user_in_company(company_id))
  WITH CHECK (api.is_developer() OR api.user_in_company(company_id));

-- DELETE: company member (cascading removes children)
CREATE POLICY locations_delete ON api.locations
  FOR DELETE TO authenticated
  USING (api.is_developer() OR api.user_in_company(company_id));

-- ============================================================
-- 10. RLS: location_drawings
-- ============================================================
ALTER TABLE api.location_drawings ENABLE ROW LEVEL SECURITY;
ALTER TABLE api.location_drawings FORCE ROW LEVEL SECURITY;

-- SELECT: user is in the company that owns the parent location
CREATE POLICY location_drawings_select ON api.location_drawings
  FOR SELECT TO authenticated
  USING (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.locations l
      WHERE l.id = api.location_drawings.location_id
        AND api.user_in_company(l.company_id)
    )
  );

-- INSERT
CREATE POLICY location_drawings_insert ON api.location_drawings
  FOR INSERT TO authenticated
  WITH CHECK (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.locations l
      WHERE l.id = api.location_drawings.location_id
        AND api.user_in_company(l.company_id)
    )
  );

-- UPDATE
CREATE POLICY location_drawings_update ON api.location_drawings
  FOR UPDATE TO authenticated
  USING (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.locations l
      WHERE l.id = api.location_drawings.location_id
        AND api.user_in_company(l.company_id)
    )
  )
  WITH CHECK (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.locations l
      WHERE l.id = api.location_drawings.location_id
        AND api.user_in_company(l.company_id)
    )
  );

-- DELETE
CREATE POLICY location_drawings_delete ON api.location_drawings
  FOR DELETE TO authenticated
  USING (
    api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.locations l
      WHERE l.id = api.location_drawings.location_id
        AND api.user_in_company(l.company_id)
    )
  );

-- ============================================================
-- 11. Grants
-- ============================================================
GRANT SELECT, INSERT, UPDATE, DELETE ON api.locations TO authenticated;
GRANT ALL ON api.locations TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON api.location_drawings TO authenticated;
GRANT ALL ON api.location_drawings TO service_role;

-- ============================================================
-- 12. Bulk task generation RPC
--     Creates one task per location within a selected range.
-- ============================================================
CREATE OR REPLACE FUNCTION api.bulk_create_tasks_for_locations(
  p_location_ids  uuid[],
  p_title         text,
  p_description   text DEFAULT NULL,
  p_category_id   uuid DEFAULT NULL,
  p_project_id    uuid DEFAULT NULL,
  p_company_id    uuid DEFAULT NULL,
  p_priority      text DEFAULT 'medium',
  p_status        text DEFAULT 'not_started',
  p_assigned_to   uuid DEFAULT NULL,
  p_due_date      timestamptz DEFAULT NULL,
  p_template_id   uuid DEFAULT NULL
)
RETURNS SETOF uuid AS $$
DECLARE
  loc_id uuid;
  loc_name text;
  new_id uuid;
BEGIN
  FOREACH loc_id IN ARRAY p_location_ids LOOP
    SELECT name INTO loc_name FROM api.locations WHERE id = loc_id;
    new_id := gen_random_uuid();

    INSERT INTO api.tasks (
      id, title, description, category_id, project_id, company_id,
      priority, status, assigned_to, created_by, due_date,
      location_id, template_id, is_active, created_at
    ) VALUES (
      new_id,
      p_title || ' — ' || COALESCE(loc_name, 'Unknown'),
      p_description,
      p_category_id,
      p_project_id,
      p_company_id,
      p_priority,
      p_status,
      p_assigned_to,
      auth.uid(),
      p_due_date,
      loc_id,
      p_template_id,
      true,
      now()
    );

    RETURN NEXT new_id;
  END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

COMMENT ON FUNCTION api.bulk_create_tasks_for_locations IS 'Creates one task per location from selected location IDs. Title is suffixed with location name.';

GRANT EXECUTE ON FUNCTION api.bulk_create_tasks_for_locations TO authenticated;
