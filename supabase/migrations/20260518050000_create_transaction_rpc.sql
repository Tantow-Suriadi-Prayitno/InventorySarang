

DROP TRIGGER IF EXISTS on_transaction_insert ON transactions;

-- Buat / ganti fungsi RPC
CREATE OR REPLACE FUNCTION create_transaction(
  p_product_id uuid,
  p_type text,
  p_quantity integer,
  p_price_per_unit numeric,
  p_note text DEFAULT '',
  p_reference text DEFAULT ''
)
RETURNS transactions
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  new_tx transactions;
BEGIN
  IF p_type NOT IN ('in', 'out') THEN
    RAISE EXCEPTION 'Tipe transaksi harus ''in'' atau ''out''';
  END IF;


  IF p_quantity <= 0 THEN
    RAISE EXCEPTION 'Jumlah harus lebih dari 0';
  END IF;


  IF p_type = 'out' THEN
    IF (SELECT stock FROM products WHERE id = p_product_id) < p_quantity THEN
      RAISE EXCEPTION 'Stok tidak mencukupi';
    END IF;
  END IF;


  INSERT INTO transactions (product_id, type, quantity, price_per_unit, note, reference)
  VALUES (p_product_id, p_type, p_quantity, p_price_per_unit, p_note, p_reference)
  RETURNING * INTO new_tx;


  IF p_type = 'in' THEN
    UPDATE products
    SET stock = stock + p_quantity, updated_at = now()
    WHERE id = p_product_id;
  ELSE
    UPDATE products
    SET stock = stock - p_quantity, updated_at = now()
    WHERE id = p_product_id;
  END IF;

  RETURN new_tx;
END;
$$;

-- Berikan akses ke anon & authenticated agar bisa dipanggil dari aplikasi
GRANT EXECUTE ON FUNCTION create_transaction(uuid, text, integer, numeric, text, text) TO anon, authenticated;
