-- Collaborators can list coparticipants via fixed RLS, but attachment listing still uses
-- relationship + object IN queries; edge cases can hide rows. This RPC mirrors task visibility:
-- security definer, same access rules as reading the target (task or checklist item).

CREATE OR REPLACE FUNCTION api.attachment_objects_for_target(p_target_id uuid)
RETURNS SETOF api.object
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'api', 'pg_catalog'
AS $$
    SELECT o.*
    FROM api.object o
    INNER JOIN api.relationship r
        ON r.subject_id = o.id
       AND r.predicate = 'attached_to'
       AND r.valid_until IS NULL
       AND r.target_id = p_target_id
    WHERE o.type = 'attachment'
      AND o.status <> 'archived'
      AND (
          api.user_has_granted_access_to_target(p_target_id)
          OR EXISTS (
              SELECT 1
              FROM api.object t
              WHERE t.id = p_target_id
                AND api.user_in_org(t.org_id)
          )
          OR EXISTS (
              SELECT 1
              FROM api.relationship c
              WHERE c.subject_id = p_target_id
                AND c.predicate = 'child_of'
                AND c.valid_until IS NULL
                AND api.user_has_granted_access_to_target(c.target_id)
          )
      );
$$;

REVOKE ALL ON FUNCTION api.attachment_objects_for_target(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION api.attachment_objects_for_target(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
