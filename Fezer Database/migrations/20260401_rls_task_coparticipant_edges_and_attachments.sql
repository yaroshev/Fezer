-- Collaborators: see other participants' grants + attachment/child edges on the same task.
-- IMPORTANT: Do not use EXISTS (SELECT ... FROM api.relationship ...) inside rel_select —
-- that re-evaluates RLS on relationship and causes infinite recursion.
-- Use SECURITY DEFINER helper to read grants without RLS.

CREATE OR REPLACE FUNCTION api.user_has_granted_access_to_target(p_target_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM api.relationship g
        WHERE g.target_id = p_target_id
          AND g.predicate = 'granted_access'
          AND g.valid_until IS NULL
          AND g.subject_id = auth.uid()
    );
$$;

REVOKE ALL ON FUNCTION api.user_has_granted_access_to_target(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION api.user_has_granted_access_to_target(uuid) TO authenticated;

DROP POLICY IF EXISTS rel_select ON api.relationship;
CREATE POLICY rel_select ON api.relationship
    FOR SELECT TO authenticated
    USING (
        api.user_in_org(org_id)
        OR (
            subject_id = auth.uid()
            AND predicate = 'granted_access'
            AND valid_until IS NULL
        )
        OR (
            valid_until IS NULL
            AND predicate IN (
                'granted_access',
                'attached_to',
                'child_of',
                'allocated_to_task'
            )
            AND api.user_has_granted_access_to_target(api.relationship.target_id)
        )
    );

DROP POLICY IF EXISTS obj_select ON api.object;
CREATE POLICY obj_select ON api.object
    FOR SELECT TO authenticated
    USING (
        api.user_in_org(org_id)
        OR api.user_has_granted_access_to_target(id)
        OR EXISTS (
            SELECT 1
            FROM api.relationship link
            WHERE link.subject_id = id
              AND link.valid_until IS NULL
              AND link.predicate IN ('attached_to', 'child_of')
              AND api.user_has_granted_access_to_target(link.target_id)
        )
        OR EXISTS (
            SELECT 1
            FROM api.relationship alloc
            WHERE alloc.subject_id = id
              AND alloc.valid_until IS NULL
              AND alloc.predicate = 'allocated_to_task'
              AND api.user_has_granted_access_to_target(alloc.target_id)
        )
        OR (
            type = 'task'
            AND (meta ? 'parent_task_id')
            AND api.user_has_granted_access_to_target((api.object.meta->>'parent_task_id')::uuid)
        )
    );

NOTIFY pgrst, 'reload schema';
