-- Authorization roles must come from server-controlled app_metadata.
-- user_metadata is editable by the authenticated user and must never grant privileges.

DROP POLICY IF EXISTS "Admin can insert categories" ON public.categories;
DROP POLICY IF EXISTS "Admin can update categories" ON public.categories;
DROP POLICY IF EXISTS "Admin can delete categories" ON public.categories;

CREATE POLICY "Admin can insert categories" ON public.categories FOR INSERT TO authenticated
  WITH CHECK (COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'));
CREATE POLICY "Admin can update categories" ON public.categories FOR UPDATE TO authenticated
  USING (COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'))
  WITH CHECK (COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'));
CREATE POLICY "Admin can delete categories" ON public.categories FOR DELETE TO authenticated
  USING (COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('Admin', 'SuperAdmin'));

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
SET search_path = public
AS $$
DECLARE
  old_tx public.transactions;
  new_tx public.transactions;
  old_stock_delta integer;
  new_stock_delta integer;
BEGIN
  IF lower(COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '')) NOT IN ('admin', 'superadmin') THEN
    RAISE EXCEPTION 'Hanya Admin atau Super Admin yang dapat mengedit transaksi';
  END IF;
  IF p_quantity <= 0 THEN RAISE EXCEPTION 'Jumlah harus lebih dari 0'; END IF;

  SELECT * INTO old_tx FROM public.transactions WHERE id = p_transaction_id FOR UPDATE;
  IF old_tx.id IS NULL THEN RAISE EXCEPTION 'Transaksi tidak ditemukan'; END IF;

  old_stock_delta := CASE WHEN old_tx.type = 'in' THEN old_tx.quantity ELSE -old_tx.quantity END;
  new_stock_delta := CASE WHEN old_tx.type = 'in' THEN p_quantity ELSE -p_quantity END;
  IF old_tx.type = 'out' AND (SELECT stock FROM public.products WHERE id = old_tx.product_id) + old_tx.quantity < p_quantity THEN
    RAISE EXCEPTION 'Stok tidak mencukupi untuk perubahan ini';
  END IF;

  UPDATE public.products SET stock = stock - old_stock_delta + new_stock_delta, updated_at = now()
  WHERE id = old_tx.product_id;
  UPDATE public.transactions SET quantity = p_quantity, price_per_unit = p_price_per_unit,
    note = p_note, reference = p_reference, updated_at = now()
  WHERE id = p_transaction_id RETURNING * INTO new_tx;

  INSERT INTO public.transaction_logs (transaction_id, action, changed_by, changed_by_email, old_data, new_data)
  VALUES (p_transaction_id, 'updated', auth.uid(), auth.jwt() ->> 'email', to_jsonb(old_tx), to_jsonb(new_tx));
  RETURN new_tx;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.update_transaction(uuid, integer, numeric, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.update_transaction(uuid, integer, numeric, text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
