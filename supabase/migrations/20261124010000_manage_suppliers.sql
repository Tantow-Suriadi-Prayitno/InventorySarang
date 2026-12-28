DROP POLICY IF EXISTS "Anyone can update suppliers" ON suppliers;
CREATE POLICY "Anyone can update suppliers"
  ON suppliers FOR UPDATE TO authenticated
  USING (
    lower(COALESCE(
      auth.jwt() -> 'app_metadata' ->> 'role',
      auth.jwt() -> 'app_metadata' ->> 'role_name',
      auth.jwt() -> 'app_metadata' ->> 'user_role',
      auth.jwt() -> 'app_metadata' ->> 'access_role',
      ''
    )) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  )
  WITH CHECK (
    lower(COALESCE(
      auth.jwt() -> 'app_metadata' ->> 'role',
      auth.jwt() -> 'app_metadata' ->> 'role_name',
      auth.jwt() -> 'app_metadata' ->> 'user_role',
      auth.jwt() -> 'app_metadata' ->> 'access_role',
      ''
    )) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  );

DROP POLICY IF EXISTS "Anyone can delete suppliers" ON suppliers;
CREATE POLICY "Anyone can delete suppliers"
  ON suppliers FOR DELETE TO authenticated
  USING (
    lower(COALESCE(
      auth.jwt() -> 'app_metadata' ->> 'role',
      auth.jwt() -> 'app_metadata' ->> 'role_name',
      auth.jwt() -> 'app_metadata' ->> 'user_role',
      auth.jwt() -> 'app_metadata' ->> 'access_role',
      ''
    )) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  );

NOTIFY pgrst, 'reload schema';
