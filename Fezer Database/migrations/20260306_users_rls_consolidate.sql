-- Drop all existing users policies
DROP POLICY IF EXISTS insert_own_profile ON api.users;
DROP POLICY IF EXISTS select_self_only ON api.users;
DROP POLICY IF EXISTS update_self_or_admin ON api.users;
DROP POLICY IF EXISTS "Users can update own avatar" ON api.users;
DROP POLICY IF EXISTS "Users can update own profile" ON api.users;
DROP POLICY IF EXISTS users_company_peers_select ON api.users;
DROP POLICY IF EXISTS users_insert_service_role ON api.users;
DROP POLICY IF EXISTS users_self_select ON api.users;
DROP POLICY IF EXISTS users_self_update ON api.users;
DROP POLICY IF EXISTS users_task_peers_select ON api.users;

-- 1. SELECT: own row, or developer sees all, or company/task peers
CREATE POLICY users_select ON api.users FOR SELECT TO authenticated
  USING (
    api.users.id = auth.uid()
    OR api.is_developer()
    OR EXISTS (
      SELECT 1 FROM api.company_members c1
      JOIN api.company_members c2 ON c1.company_id = c2.company_id
      WHERE c1.user_id = auth.uid() AND c2.user_id = api.users.id
    )
    OR EXISTS (
      SELECT 1 FROM api.task_collaborators tc
      WHERE tc.task_id IN (SELECT task_id FROM api.task_collaborators WHERE user_id = auth.uid())
      AND tc.user_id = api.users.id
    )
  );

-- 2. UPDATE: own row or developer
CREATE POLICY users_update ON api.users FOR UPDATE TO authenticated
  USING (api.users.id = auth.uid() OR api.is_developer())
  WITH CHECK (api.users.id = auth.uid() OR api.is_developer());

-- 3. INSERT: own row only (ensure_user_self, id = auth.uid())
CREATE POLICY users_insert ON api.users FOR INSERT TO authenticated
  WITH CHECK (api.users.id = auth.uid());

-- 4. Keep service_role insert for RPC/backend
CREATE POLICY users_insert_service_role ON api.users FOR INSERT TO service_role
  WITH CHECK (true);
