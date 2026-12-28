DROP POLICY IF EXISTS "Anyone can insert categories" ON categories;
DROP POLICY IF EXISTS "Anyone can update categories" ON categories;
DROP POLICY IF EXISTS "Admin can insert categories" ON categories;
DROP POLICY IF EXISTS "Admin can update categories" ON categories;
DROP POLICY IF EXISTS "Admin can delete categories" ON categories;

CREATE POLICY "Admin can insert categories" ON categories FOR INSERT TO authenticated
  WITH CHECK (COALESCE(auth.jwt() -> 'user_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'));
CREATE POLICY "Admin can update categories" ON categories FOR UPDATE TO authenticated
  USING (COALESCE(auth.jwt() -> 'user_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'))
  WITH CHECK (COALESCE(auth.jwt() -> 'user_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'));
CREATE POLICY "Admin can delete categories" ON categories FOR DELETE TO authenticated
  USING (COALESCE(auth.jwt() -> 'user_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'));