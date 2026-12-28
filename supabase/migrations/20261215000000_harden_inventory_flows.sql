DROP POLICY IF EXISTS "Anyone can view categories" ON public.categories;
CREATE POLICY "Authenticated users can view categories"
  ON public.categories FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Anyone can view products" ON public.products;
DROP POLICY IF EXISTS "Anyone can insert products" ON public.products;
DROP POLICY IF EXISTS "Anyone can update products" ON public.products;
DROP POLICY IF EXISTS "Authenticated users can delete products" ON public.products;

CREATE POLICY "Authenticated users can view products"
  ON public.products FOR SELECT TO authenticated USING (true);
CREATE POLICY "Catalog managers can insert products"
  ON public.products FOR INSERT TO authenticated
  WITH CHECK (lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) IN ('admin', 'superadmin'));
CREATE POLICY "Catalog managers can update products"
  ON public.products FOR UPDATE TO authenticated
  USING (lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) IN ('admin', 'superadmin'))
  WITH CHECK (lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) IN ('admin', 'superadmin'));
CREATE POLICY "Catalog managers can delete products"
  ON public.products FOR DELETE TO authenticated
  USING (lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) IN ('admin', 'superadmin'));

DROP POLICY IF EXISTS "Anyone can view transactions" ON public.transactions;
DROP POLICY IF EXISTS "Anyone can insert transactions" ON public.transactions;
CREATE POLICY "Authenticated users can view transactions"
  ON public.transactions FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Anyone can view suppliers" ON public.suppliers;
DROP POLICY IF EXISTS "Anyone can add suppliers" ON public.suppliers;
CREATE POLICY "Authenticated users can view suppliers"
  ON public.suppliers FOR SELECT TO authenticated USING (true);
CREATE POLICY "Catalog managers can add suppliers"
  ON public.suppliers FOR INSERT TO authenticated
  WITH CHECK (lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) IN ('admin', 'superadmin'));

DROP POLICY IF EXISTS "Anyone can view purchase invoices" ON public.purchase_invoices;
CREATE POLICY "Authenticated users can view purchase invoices"
  ON public.purchase_invoices FOR SELECT TO authenticated USING (true);

DROP POLICY IF EXISTS "Anyone can view purchase invoice items" ON public.purchase_invoice_items;
CREATE POLICY "Authenticated users can view purchase invoice items"
  ON public.purchase_invoice_items FOR SELECT TO authenticated USING (true);

CREATE OR REPLACE FUNCTION public.create_transaction(
  p_product_id uuid,
  p_type text,
  p_quantity integer,
  p_price_per_unit numeric,
  p_note text DEFAULT '',
  p_reference text DEFAULT ''
)
RETURNS public.transactions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  new_tx public.transactions;
  current_stock integer;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Silakan masuk terlebih dahulu'; END IF;
  IF p_type IS NULL OR p_type NOT IN ('in', 'out') THEN RAISE EXCEPTION 'Tipe transaksi harus ''in'' atau ''out'''; END IF;
  IF p_quantity IS NULL OR p_quantity <= 0 THEN RAISE EXCEPTION 'Jumlah harus lebih dari 0'; END IF;
  IF p_price_per_unit IS NULL OR p_price_per_unit < 0 THEN RAISE EXCEPTION 'Harga per unit tidak boleh kurang dari nol'; END IF;

  SELECT stock INTO current_stock
  FROM public.products
  WHERE id = p_product_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Produk tidak ditemukan'; END IF;
  IF p_type = 'out' AND current_stock < p_quantity THEN
    RAISE EXCEPTION 'Stok tidak mencukupi. Tersedia: %', current_stock;
  END IF;

  UPDATE public.products
  SET stock = CASE WHEN p_type = 'in' THEN stock + p_quantity ELSE stock - p_quantity END,
      updated_at = now()
  WHERE id = p_product_id;

  INSERT INTO public.transactions (product_id, type, quantity, price_per_unit, note, reference)
  VALUES (p_product_id, p_type, p_quantity, p_price_per_unit, COALESCE(p_note, ''), COALESCE(p_reference, ''))
  RETURNING * INTO new_tx;

  RETURN new_tx;
END;
$$;

CREATE OR REPLACE FUNCTION public.update_transaction(
  p_transaction_id uuid,
  p_quantity integer,
  p_price_per_unit numeric,
  p_note text DEFAULT '',
  p_reference text DEFAULT ''
)
RETURNS public.transactions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  old_tx public.transactions;
  new_tx public.transactions;
  stock_adjustment integer;
BEGIN
  IF lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) NOT IN ('admin', 'superadmin') THEN
    RAISE EXCEPTION 'Hanya Admin atau Super Admin yang dapat mengedit transaksi';
  END IF;
  IF p_quantity IS NULL OR p_quantity <= 0 THEN RAISE EXCEPTION 'Jumlah harus lebih dari 0'; END IF;
  IF p_price_per_unit IS NULL OR p_price_per_unit < 0 THEN RAISE EXCEPTION 'Harga per unit tidak boleh kurang dari nol'; END IF;

  SELECT * INTO old_tx
  FROM public.transactions
  WHERE id = p_transaction_id
  FOR UPDATE;
  IF old_tx.id IS NULL THEN RAISE EXCEPTION 'Transaksi tidak ditemukan'; END IF;
  IF old_tx.purchase_invoice_item_id IS NOT NULL THEN
    RAISE EXCEPTION 'Transaksi invoice pembelian hanya dapat diedit dari laporan pembelian';
  END IF;

  stock_adjustment := CASE WHEN old_tx.type = 'in' THEN p_quantity - old_tx.quantity ELSE old_tx.quantity - p_quantity END;
  UPDATE public.products
  SET stock = stock + stock_adjustment, updated_at = now()
  WHERE id = old_tx.product_id AND stock + stock_adjustment >= 0;
  IF NOT FOUND THEN RAISE EXCEPTION 'Stok tidak mencukupi untuk perubahan ini'; END IF;

  UPDATE public.transactions
  SET quantity = p_quantity,
      price_per_unit = p_price_per_unit,
      note = COALESCE(p_note, ''),
      reference = COALESCE(p_reference, ''),
      updated_at = now()
  WHERE id = p_transaction_id
  RETURNING * INTO new_tx;

  INSERT INTO public.transaction_logs (transaction_id, action, changed_by, changed_by_email, old_data, new_data)
  VALUES (p_transaction_id, 'updated', auth.uid(), auth.jwt() ->> 'email', to_jsonb(old_tx), to_jsonb(new_tx));

  RETURN new_tx;
END;
$$;

REVOKE ALL ON FUNCTION public.create_transaction(uuid, text, integer, numeric, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_transaction(uuid, text, integer, numeric, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.update_transaction(uuid, integer, numeric, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_transaction(uuid, integer, numeric, text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.create_purchase_invoice(uuid, text, text, text, numeric, date, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_purchase_invoice(uuid, text, text, text, numeric, date, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.set_purchase_invoice_status(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_purchase_invoice_status(uuid, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.update_purchase_invoice_prices(uuid, text, numeric, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_purchase_invoice_prices(uuid, text, numeric, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.set_purchase_invoice_payment_status(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_purchase_invoice_payment_status(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.refresh_purchase_invoice_totals(uuid) FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION public.save_bundle(uuid, text, text, text, text, numeric, boolean, boolean, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_bundle(uuid, text, text, text, text, numeric, boolean, boolean, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.delete_bundle(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_bundle(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
