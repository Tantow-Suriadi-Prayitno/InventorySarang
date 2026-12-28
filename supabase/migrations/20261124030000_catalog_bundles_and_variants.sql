CREATE TABLE IF NOT EXISTS public.brands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS brands_name_lower_unique
  ON public.brands (lower(name));

CREATE TABLE IF NOT EXISTS public.bundles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  sku text NOT NULL UNIQUE,
  description text NOT NULL DEFAULT '',
  margin_type text NOT NULL DEFAULT 'percent' CHECK (margin_type IN ('percent', 'nominal')),
  margin_value numeric(12, 2) NOT NULL DEFAULT 0 CHECK (margin_value >= 0),
  cost_total numeric(14, 2) NOT NULL DEFAULT 0,
  sale_price numeric(14, 2) NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  store_visible boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.bundle_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  bundle_id uuid NOT NULL REFERENCES public.bundles(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
  quantity integer NOT NULL CHECK (quantity > 0),
  UNIQUE (bundle_id, product_id)
);

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS brand_id uuid REFERENCES public.brands(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS variant_name text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS variant_attributes jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS store_visible boolean NOT NULL DEFAULT false;

INSERT INTO public.brands (name)
SELECT DISTINCT trim(brand)
FROM public.products
WHERE COALESCE(trim(brand), '') <> ''
ON CONFLICT DO NOTHING;

UPDATE public.products AS product
SET brand_id = brand.id
FROM public.brands AS brand
WHERE product.brand_id IS NULL
  AND lower(trim(product.brand)) = lower(brand.name);

CREATE OR REPLACE FUNCTION public.clear_legacy_product_brand_before_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  UPDATE public.products SET brand = '' WHERE brand_id = OLD.id;
  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS clear_legacy_product_brand_before_delete ON public.brands;
CREATE TRIGGER clear_legacy_product_brand_before_delete
  BEFORE DELETE ON public.brands
  FOR EACH ROW
  EXECUTE FUNCTION public.clear_legacy_product_brand_before_delete();

ALTER TABLE public.brands ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bundles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bundle_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view brands" ON public.brands;
CREATE POLICY "Anyone can view brands"
  ON public.brands FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "Catalog managers can add brands" ON public.brands;
CREATE POLICY "Catalog managers can add brands"
  ON public.brands FOR INSERT TO authenticated
  WITH CHECK (
    lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'role_name', auth.jwt() -> 'app_metadata' ->> 'user_role', auth.jwt() -> 'app_metadata' ->> 'access_role', '')) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  );

DROP POLICY IF EXISTS "Catalog managers can update brands" ON public.brands;
CREATE POLICY "Catalog managers can update brands"
  ON public.brands FOR UPDATE TO authenticated
  USING (
    lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'role_name', auth.jwt() -> 'app_metadata' ->> 'user_role', auth.jwt() -> 'app_metadata' ->> 'access_role', '')) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  )
  WITH CHECK (
    lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'role_name', auth.jwt() -> 'app_metadata' ->> 'user_role', auth.jwt() -> 'app_metadata' ->> 'access_role', '')) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  );

DROP POLICY IF EXISTS "Catalog managers can delete brands" ON public.brands;
CREATE POLICY "Catalog managers can delete brands"
  ON public.brands FOR DELETE TO authenticated
  USING (
    lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'role_name', auth.jwt() -> 'app_metadata' ->> 'user_role', auth.jwt() -> 'app_metadata' ->> 'access_role', '')) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  );

DROP POLICY IF EXISTS "Anyone can view bundles" ON public.bundles;
CREATE POLICY "Anyone can view bundles"
  ON public.bundles FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "Anyone can view bundle items" ON public.bundle_items;
CREATE POLICY "Anyone can view bundle items"
  ON public.bundle_items FOR SELECT TO anon, authenticated USING (true);

CREATE OR REPLACE FUNCTION public.save_bundle(
  p_bundle_id uuid,
  p_name text,
  p_sku text,
  p_description text,
  p_margin_type text,
  p_margin_value numeric,
  p_is_active boolean,
  p_store_visible boolean,
  p_items jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  saved_id uuid;
  item jsonb;
  item_product_id uuid;
  item_quantity integer;
  total_cost numeric(14, 2);
  price numeric(14, 2);
BEGIN
  IF NOT (
    lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'role_name', auth.jwt() -> 'app_metadata' ->> 'user_role', auth.jwt() -> 'app_metadata' ->> 'access_role', '')) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  ) THEN RAISE EXCEPTION 'Hanya Admin atau Super Admin yang dapat mengelola bundling'; END IF;
  IF COALESCE(trim(p_name), '') = '' OR COALESCE(trim(p_sku), '') = '' THEN
    RAISE EXCEPTION 'Nama dan SKU bundling wajib diisi';
  END IF;
  IF p_margin_type NOT IN ('percent', 'nominal') OR p_margin_value < 0 THEN
    RAISE EXCEPTION 'Jenis atau nilai margin tidak valid';
  END IF;
  IF jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'Bundling harus memiliki minimal satu produk';
  END IF;
  IF EXISTS (SELECT 1 FROM public.products WHERE lower(sku) = lower(trim(p_sku)))
     OR EXISTS (SELECT 1 FROM public.bundles WHERE lower(sku) = lower(trim(p_sku)) AND id IS DISTINCT FROM p_bundle_id) THEN
    RAISE EXCEPTION 'SKU bundling sudah digunakan';
  END IF;

  SELECT COALESCE(SUM(product.cost_price * item.quantity), 0)
  INTO total_cost
  FROM jsonb_to_recordset(p_items) AS item(product_id uuid, quantity integer)
  JOIN public.products product ON product.id = item.product_id;
  IF total_cost <= 0 THEN RAISE EXCEPTION 'Harga modal produk bundling harus lebih dari nol'; END IF;

  price := total_cost + CASE
    WHEN p_margin_type = 'percent' THEN ROUND(total_cost * p_margin_value / 100, 2)
    ELSE p_margin_value
  END;

  IF p_bundle_id IS NULL THEN
    INSERT INTO public.bundles (name, sku, description, margin_type, margin_value, cost_total, sale_price, is_active, store_visible)
    VALUES (trim(p_name), trim(p_sku), COALESCE(p_description, ''), p_margin_type, p_margin_value, total_cost, price, COALESCE(p_is_active, true), COALESCE(p_store_visible, false))
    RETURNING id INTO saved_id;
  ELSE
    UPDATE public.bundles
    SET name = trim(p_name), sku = trim(p_sku), description = COALESCE(p_description, ''),
        margin_type = p_margin_type, margin_value = p_margin_value, cost_total = total_cost,
        sale_price = price, is_active = COALESCE(p_is_active, true),
        store_visible = COALESCE(p_store_visible, false), updated_at = now()
    WHERE id = p_bundle_id
    RETURNING id INTO saved_id;
    IF saved_id IS NULL THEN RAISE EXCEPTION 'Bundling tidak ditemukan'; END IF;
    DELETE FROM public.bundle_items WHERE bundle_id = saved_id;
  END IF;

  FOR item IN SELECT value FROM jsonb_array_elements(p_items)
  LOOP
    item_product_id := (item->>'product_id')::uuid;
    item_quantity := (item->>'quantity')::integer;
    IF item_quantity IS NULL OR item_quantity <= 0 THEN
      RAISE EXCEPTION 'Jumlah produk bundling harus lebih dari nol';
    END IF;
    INSERT INTO public.bundle_items (bundle_id, product_id, quantity)
    VALUES (saved_id, item_product_id, item_quantity);
  END LOOP;

  RETURN saved_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_bundle(p_bundle_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT (
    lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', auth.jwt() -> 'app_metadata' ->> 'role_name', auth.jwt() -> 'app_metadata' ->> 'user_role', auth.jwt() -> 'app_metadata' ->> 'access_role', '')) IN ('admin', 'superadmin')
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["Admin"]'::jsonb
    OR auth.jwt() -> 'app_metadata' -> 'roles' @> '["SuperAdmin"]'::jsonb
  ) THEN RAISE EXCEPTION 'Hanya Admin atau Super Admin yang dapat mengelola bundling'; END IF;
  DELETE FROM public.bundles WHERE id = p_bundle_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Bundling tidak ditemukan'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.prevent_product_bundle_sku_conflict()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.bundles WHERE lower(sku) = lower(NEW.sku)) THEN
    RAISE EXCEPTION 'SKU sudah digunakan oleh bundling';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS prevent_product_bundle_sku_conflict ON public.products;
CREATE TRIGGER prevent_product_bundle_sku_conflict
  BEFORE INSERT OR UPDATE OF sku ON public.products
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_product_bundle_sku_conflict();

CREATE OR REPLACE FUNCTION public.refresh_bundles_after_cost_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.cost_price IS DISTINCT FROM OLD.cost_price THEN
    UPDATE public.bundles AS bundle
    SET cost_total = totals.cost_total,
        sale_price = totals.cost_total + CASE
          WHEN bundle.margin_type = 'percent' THEN ROUND(totals.cost_total * bundle.margin_value / 100, 2)
          ELSE bundle.margin_value
        END,
        updated_at = now()
    FROM (
      SELECT item.bundle_id, SUM(product.cost_price * item.quantity)::numeric(14, 2) AS cost_total
      FROM public.bundle_items AS item
      JOIN public.products AS product ON product.id = item.product_id
      WHERE item.bundle_id IN (SELECT bundle_id FROM public.bundle_items WHERE product_id = NEW.id)
      GROUP BY item.bundle_id
    ) AS totals
    WHERE bundle.id = totals.bundle_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS refresh_bundles_after_cost_change ON public.products;
CREATE TRIGGER refresh_bundles_after_cost_change
  AFTER UPDATE OF cost_price ON public.products
  FOR EACH ROW
  EXECUTE FUNCTION public.refresh_bundles_after_cost_change();

GRANT EXECUTE ON FUNCTION public.save_bundle(uuid, text, text, text, text, numeric, boolean, boolean, jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.delete_bundle(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
