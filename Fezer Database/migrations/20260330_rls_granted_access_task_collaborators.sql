-- Task sharing uses api.relationship rows: subject_id = collaborator user, target_id = task,
-- predicate = granted_access, org_id = task's org.
-- Standard RLS only allows reads when the viewer is in that org. Collaborators invited from
-- another account are often not org members, so they could not see the edge or the task object.
-- This extends SELECT (and collaborator self-update) for active granted_access edges.

-- OBJECT: allow read when the viewer is the granted subject on an active grant to this object
DROP POLICY IF EXISTS obj_select ON api.object;
CREATE POLICY obj_select ON api.object
    FOR SELECT TO authenticated
    USING (
        api.user_in_org(org_id)
        OR EXISTS (
            SELECT 1
            FROM api.relationship r
            WHERE r.target_id = id
              AND r.subject_id = auth.uid()
              AND r.predicate = 'granted_access'
              AND r.valid_until IS NULL
        )
    );

-- RELATIONSHIP: allow the grant subject to read their own granted_access rows (even outside org)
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
    );

-- RELATIONSHIP: allow collaborator to update own grant (meta toggles, leaving = valid_until)
DROP POLICY IF EXISTS rel_update ON api.relationship;
CREATE POLICY rel_update ON api.relationship
    FOR UPDATE TO authenticated
    USING (
        api.user_org_role(org_id) IN ('owner', 'admin', 'member')
        OR (
            subject_id = auth.uid()
            AND predicate = 'granted_access'
        )
    );
