-- Allow authenticated users to search/find any user (e.g. for company invites).
-- Keeps UPDATE/INSERT restricted; only relaxes SELECT for discoverability.
DROP POLICY IF EXISTS users_select ON api.users;

CREATE POLICY users_select ON api.users FOR SELECT TO authenticated
  USING (true);
