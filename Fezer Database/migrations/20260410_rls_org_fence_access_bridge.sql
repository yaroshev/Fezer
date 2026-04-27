-- ============================================================================
-- FEZER RLS MIGRATION: Org Fence + Access Bridge
-- 2026-04-10
--
-- Replaces per-row correlated subqueries with array-based set checks.
-- Adds cross-org read/write path for granted_access collaborators.
-- Fixes the EXISTS column-resolution bug (link.subject_id = link.id).
-- ============================================================================

-- ============================================================================
-- PHASE 1: HELPER FUNCTIONS
-- ============================================================================

-- Orgs the caller belongs to (typically 1-5 UUIDs, evaluated once per statement)
CREATE OR REPLACE FUNCTION api.my_org_ids()
RETURNS uuid[]
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
    SELECT coalesce(array_agg(org_id), '{}')
    FROM api.org_member
    WHERE user_id = auth.uid();
$$;

-- Caller's role in a specific org (NULL if not a member)
CREATE OR REPLACE FUNCTION api.my_org_role(p_org_id uuid)
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
    SELECT role FROM api.org_member
    WHERE org_id = p_org_id AND user_id = auth.uid()
    LIMIT 1;
$$;

-- All object IDs reachable via granted_access (recursive: children, attachments,
-- allocations, subtasks). Returns '{}' instantly for users with zero grants.
-- Two CTEs: edge_walk (recursive via relationship edges) then a second pass
-- picks up subtasks linked via meta.parent_task_id (legacy, no edge).
CREATE OR REPLACE FUNCTION api.my_reachable_ids()
RETURNS uuid[]
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
    WITH RECURSIVE edge_walk(id) AS (
        SELECT target_id
        FROM api.relationship
        WHERE subject_id = auth.uid()
          AND predicate = 'granted_access'
          AND valid_until IS NULL

        UNION

        SELECT r.subject_id
        FROM api.relationship r
        INNER JOIN edge_walk ew ON r.target_id = ew.id
        WHERE r.valid_until IS NULL
          AND r.predicate IN ('child_of', 'attached_to', 'allocated_to_task')
    )
    SELECT coalesce(array_agg(DISTINCT id), '{}')
    FROM (
        SELECT id FROM edge_walk
        UNION
        SELECT o.id
        FROM api.object o
        WHERE o.type = 'task'
          AND o.status <> 'archived'
          AND o.meta ->> 'parent_task_id' IN (SELECT id::text FROM edge_walk)
    ) all_ids;
$$;

-- Supporting index for the subtask branch
CREATE INDEX IF NOT EXISTS idx_obj_meta_parent_task
    ON api.object((meta ->> 'parent_task_id'))
    WHERE type = 'task' AND meta ? 'parent_task_id';

-- ============================================================================
-- PHASE 2: REPLACE ALL POLICIES (single transaction)
-- ============================================================================

BEGIN;

-- Drop every existing policy on the 6 core tables -------------------------

DROP POLICY IF EXISTS org_select ON api.org;
DROP POLICY IF EXISTS org_insert ON api.org;
DROP POLICY IF EXISTS org_update ON api.org;

DROP POLICY IF EXISTS orgm_select ON api.org_member;
DROP POLICY IF EXISTS orgm_insert ON api.org_member;
DROP POLICY IF EXISTS orgm_update ON api.org_member;
DROP POLICY IF EXISTS orgm_delete ON api.org_member;

DROP POLICY IF EXISTS obj_select ON api.object;
DROP POLICY IF EXISTS obj_insert ON api.object;
DROP POLICY IF EXISTS obj_update_admin ON api.object;
DROP POLICY IF EXISTS obj_update_own ON api.object;
DROP POLICY IF EXISTS obj_update_collaborator ON api.object;
DROP POLICY IF EXISTS obj_delete ON api.object;

DROP POLICY IF EXISTS loc_select ON api.location;
DROP POLICY IF EXISTS loc_insert ON api.location;
DROP POLICY IF EXISTS loc_insert_collaborator ON api.location;

DROP POLICY IF EXISTS evt_select ON api.event;
DROP POLICY IF EXISTS evt_insert ON api.event;
DROP POLICY IF EXISTS evt_insert_collaborator ON api.event;

DROP POLICY IF EXISTS rel_select ON api.relationship;
DROP POLICY IF EXISTS rel_insert ON api.relationship;
DROP POLICY IF EXISTS rel_insert_collaborator ON api.relationship;
DROP POLICY IF EXISTS rel_update ON api.relationship;
DROP POLICY IF EXISTS rel_delete ON api.relationship;

-- ORG ----------------------------------------------------------------------

CREATE POLICY org_select ON api.org
    FOR SELECT TO authenticated
    USING (id = ANY(api.my_org_ids()));

CREATE POLICY org_insert ON api.org
    FOR INSERT TO authenticated
    WITH CHECK (created_by = auth.uid());

CREATE POLICY org_update ON api.org
    FOR UPDATE TO authenticated
    USING (api.my_org_role(id) IN ('owner', 'admin'));

-- ORG_MEMBER ---------------------------------------------------------------

CREATE POLICY orgm_select ON api.org_member
    FOR SELECT TO authenticated
    USING (org_id = ANY(api.my_org_ids()));

CREATE POLICY orgm_insert ON api.org_member
    FOR INSERT TO authenticated
    WITH CHECK (api.my_org_role(org_id) IN ('owner', 'admin'));

CREATE POLICY orgm_update ON api.org_member
    FOR UPDATE TO authenticated
    USING (api.my_org_role(org_id) IN ('owner', 'admin'));

CREATE POLICY orgm_delete ON api.org_member
    FOR DELETE TO authenticated
    USING (api.my_org_role(org_id) IN ('owner', 'admin'));

-- OBJECT (org fence + access bridge) ---------------------------------------

CREATE POLICY obj_select ON api.object
    FOR SELECT TO authenticated
    USING (
        org_id = ANY(api.my_org_ids())
        OR id = ANY(api.my_reachable_ids())
    );

CREATE POLICY obj_insert ON api.object
    FOR INSERT TO authenticated
    WITH CHECK (
        org_id = ANY(api.my_org_ids())
        AND api.my_org_role(org_id) IN ('owner', 'admin', 'member')
    );

CREATE POLICY obj_update_admin ON api.object
    FOR UPDATE TO authenticated
    USING (api.my_org_role(org_id) IN ('owner', 'admin'));

CREATE POLICY obj_update_own ON api.object
    FOR UPDATE TO authenticated
    USING (
        api.my_org_role(org_id) = 'member'
        AND created_by = auth.uid()
    );

CREATE POLICY obj_update_collaborator ON api.object
    FOR UPDATE TO authenticated
    USING (id = ANY(api.my_reachable_ids()));

CREATE POLICY obj_delete ON api.object
    FOR DELETE TO authenticated
    USING (api.my_org_role(org_id) IN ('owner', 'admin'));

-- LOCATION (org fence + access bridge) -------------------------------------

CREATE POLICY loc_select ON api.location
    FOR SELECT TO authenticated
    USING (
        org_id = ANY(api.my_org_ids())
        OR object_id = ANY(api.my_reachable_ids())
    );

CREATE POLICY loc_insert ON api.location
    FOR INSERT TO authenticated
    WITH CHECK (
        (org_id = ANY(api.my_org_ids())
         AND api.my_org_role(org_id) IN ('owner', 'admin', 'member', 'field_crew'))
        OR
        (recorded_by = auth.uid()
         AND object_id = ANY(api.my_reachable_ids()))
    );

-- EVENT (org fence + access bridge) ----------------------------------------

CREATE POLICY evt_select ON api.event
    FOR SELECT TO authenticated
    USING (
        org_id = ANY(api.my_org_ids())
        OR object_id = ANY(api.my_reachable_ids())
    );

CREATE POLICY evt_insert ON api.event
    FOR INSERT TO authenticated
    WITH CHECK (
        (org_id = ANY(api.my_org_ids())
         AND api.my_org_role(org_id) IN ('owner', 'admin', 'member', 'field_crew'))
        OR
        (actor_id = auth.uid()
         AND object_id = ANY(api.my_reachable_ids()))
    );

-- RELATIONSHIP (org fence + access bridge) ---------------------------------

CREATE POLICY rel_select ON api.relationship
    FOR SELECT TO authenticated
    USING (
        org_id = ANY(api.my_org_ids())
        OR target_id = ANY(api.my_reachable_ids())
    );

CREATE POLICY rel_insert ON api.relationship
    FOR INSERT TO authenticated
    WITH CHECK (
        org_id = ANY(api.my_org_ids())
        AND api.my_org_role(org_id) IN ('owner', 'admin', 'member')
    );

CREATE POLICY rel_insert_collaborator ON api.relationship
    FOR INSERT TO authenticated
    WITH CHECK (
        created_by = auth.uid()
        AND target_id = ANY(api.my_reachable_ids())
    );

CREATE POLICY rel_update ON api.relationship
    FOR UPDATE TO authenticated
    USING (
        api.my_org_role(org_id) IN ('owner', 'admin', 'member')
        OR (subject_id = auth.uid() AND predicate = 'granted_access')
    );

CREATE POLICY rel_delete ON api.relationship
    FOR DELETE TO authenticated
    USING (api.my_org_role(org_id) IN ('owner', 'admin'));

COMMIT;

-- ============================================================================
-- PHASE 3: COLLABORATOR OBJECT CREATION RPC
-- ============================================================================

CREATE OR REPLACE FUNCTION api.collaborator_create_object(
    p_parent_id  uuid,
    p_predicate  text,
    p_type       text,
    p_name       text,
    p_meta       jsonb DEFAULT '{}'
)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
DECLARE
    v_uid     uuid := auth.uid();
    v_org_id  uuid;
    v_obj_id  uuid := gen_random_uuid();
BEGIN
    SELECT org_id INTO STRICT v_org_id
    FROM api.object WHERE id = p_parent_id;

    -- Caller must be org member OR have granted_access to parent (or ancestor)
    IF NOT (
        EXISTS (SELECT 1 FROM api.org_member
                WHERE org_id = v_org_id AND user_id = v_uid)
        OR EXISTS (
            WITH RECURSIVE ancestors(aid) AS (
                SELECT p_parent_id
                UNION
                SELECT r.target_id FROM api.relationship r
                INNER JOIN ancestors a ON r.subject_id = a.aid
                WHERE r.predicate IN ('child_of', 'attached_to')
                  AND r.valid_until IS NULL
            )
            SELECT 1 FROM api.relationship
            WHERE subject_id = v_uid
              AND predicate = 'granted_access'
              AND valid_until IS NULL
              AND target_id IN (SELECT aid FROM ancestors)
        )
    ) THEN
        RAISE EXCEPTION 'Not authorized';
    END IF;

    INSERT INTO api.object (id, org_id, type, name, meta, created_by)
    VALUES (v_obj_id, v_org_id, p_type, p_name, p_meta, v_uid);

    IF p_predicate IS NOT NULL THEN
        INSERT INTO api.relationship (subject_id, predicate, target_id, org_id, created_by)
        VALUES (v_obj_id, p_predicate, p_parent_id, v_org_id, v_uid);
    END IF;

    RETURN v_obj_id;
END;
$$;

REVOKE ALL ON FUNCTION api.collaborator_create_object(uuid, text, text, text, jsonb) FROM public;
GRANT EXECUTE ON FUNCTION api.collaborator_create_object(uuid, text, text, text, jsonb) TO authenticated;

-- ============================================================================
-- PHASE 4: ENSURE SECURITY DEFINER ON ALL EXISTING RPCs
-- ============================================================================

ALTER FUNCTION api.resolve_qr(text)                            SECURITY DEFINER;
ALTER FUNCTION api.request_access(uuid, text)                  SECURITY DEFINER;
ALTER FUNCTION api.respond_access_request(uuid, boolean, text) SECURITY DEFINER;
ALTER FUNCTION api.tasks_shared_with_me(boolean, int)          SECURITY DEFINER;
ALTER FUNCTION api.attachment_objects_for_target(uuid)          SECURITY DEFINER;
ALTER FUNCTION api.user_in_org(uuid)                           SECURITY DEFINER;
ALTER FUNCTION api.user_org_role(uuid)                         SECURITY DEFINER;
ALTER FUNCTION api.user_has_granted_access_to_target(uuid)     SECURITY DEFINER;

-- ============================================================================
-- PHASE 5: LEGACY TABLE POLICY FIXES
-- ============================================================================

-- chats: {public} → {authenticated}
DROP POLICY IF EXISTS chats_insert ON api.chats;
CREATE POLICY chats_insert ON api.chats
    FOR INSERT TO authenticated
    WITH CHECK (created_by = auth.uid());

-- device_tokens: {public} → {authenticated}
DROP POLICY IF EXISTS device_tokens_user_crud ON api.device_tokens;
CREATE POLICY device_tokens_user_crud ON api.device_tokens
    FOR ALL TO authenticated
    USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- notifications: restrict INSERT to service_role only
DROP POLICY IF EXISTS "System can create notifications" ON api.notifications;
CREATE POLICY notifications_insert ON api.notifications
    FOR INSERT TO service_role
    WITH CHECK (true);

-- ============================================================================
-- PHASE 6: GRANTS FOR NEW FUNCTIONS
-- ============================================================================

GRANT EXECUTE ON FUNCTION api.my_org_ids()       TO authenticated;
GRANT EXECUTE ON FUNCTION api.my_org_role(uuid)  TO authenticated;
GRANT EXECUTE ON FUNCTION api.my_reachable_ids() TO authenticated;
