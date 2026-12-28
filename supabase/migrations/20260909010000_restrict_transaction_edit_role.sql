CREATE OR REPLACE FUNCTION update_transaction(
  p_transaction_id uuid,
  p_quantity integer,
  p_price_per_unit numeric,
  p_note text DEFAULT '',
  p_reference text DEFAULT ''
)
RETURNS transactions
LANGUAGE plpgsql SECURITY DEFINER
AS $$
DECLARE
  old_tx transactions;
  new_tx transactions;
  old_stock_delta integer;
  new_stock_delta integer;
BEGIN
  IF COALESCE(auth.jwt() -> 'user_metadata' ->> 'role', '') NOT IN ('Admin', 'SuperAdmin') THEN
    RAISE EXCEPTION 'Hanya Admin atau Super Admin yang dapat mengedit transaksi';
  END IF;
  IF p_quantity <= 0 THEN RAISE EXCEPTION 'Jumlah harus lebih dari 0'; END IF;

  SELECT * INTO old_tx FROM transactions WHERE id = p_transaction_id FOR UPDATE;
  IF old_tx.id IS NULL THEN RAISE EXCEPTION 'Transaksi tidak ditemukan'; END IF;

  old_stock_delta := CASE WHEN old_tx.type = 'in' THEN old_tx.quantity ELSE -old_tx.quantity END;
  new_stock_delta := CASE WHEN old_tx.type = 'in' THEN p_quantity ELSE -p_quantity END;
  IF old_tx.type = 'out' AND (SELECT stock FROM products WHERE id = old_tx.product_id) + old_tx.quantity < p_quantity THEN
    RAISE EXCEPTION 'Stok tidak mencukupi untuk perubahan ini';
  END IF;

  UPDATE products SET stock = stock - old_stock_delta + new_stock_delta, updated_at = now()
  WHERE id = old_tx.product_id;
  UPDATE transactions SET quantity = p_quantity, price_per_unit = p_price_per_unit,
    note = p_note, reference = p_reference, updated_at = now()
  WHERE id = p_transaction_id RETURNING * INTO new_tx;

  INSERT INTO transaction_logs (transaction_id, action, changed_by, old_data, new_data)
  VALUES (p_transaction_id, 'updated', auth.uid(), to_jsonb(old_tx), to_jsonb(new_tx));
  RETURN new_tx;
END;
$$;

REVOKE EXECUTE ON FUNCTION update_transaction(uuid, integer, numeric, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION update_transaction(uuid, integer, numeric, text, text) TO authenticated;
