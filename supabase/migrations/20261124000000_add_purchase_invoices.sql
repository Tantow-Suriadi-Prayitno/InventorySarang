CREATE TABLE IF NOT EXISTS suppliers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  phone text NOT NULL DEFAULT '',
  address text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS purchase_invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  supplier_id uuid NOT NULL REFERENCES suppliers(id) ON DELETE RESTRICT,
  reference text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'success')),
  report_status text NOT NULL DEFAULT 'draft' CHECK (report_status IN ('draft', 'posted')),
  payment_status text NOT NULL DEFAULT 'unpaid' CHECK (payment_status IN ('unpaid', 'paid')),
  tax_type text NOT NULL DEFAULT 'percent' CHECK (tax_type IN ('percent', 'nominal')),
  tax_value numeric(12, 2) NOT NULL DEFAULT 11 CHECK (tax_value >= 0),
  subtotal numeric(14, 2) NOT NULL DEFAULT 0,
  tax_amount numeric(14, 2) NOT NULL DEFAULT 0,
  total_amount numeric(14, 2) NOT NULL DEFAULT 0,
  due_date date,
  note text NOT NULL DEFAULT '',
  stock_applied boolean NOT NULL DEFAULT false,
  paid_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS purchase_invoice_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  purchase_invoice_id uuid NOT NULL REFERENCES purchase_invoices(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  quantity integer NOT NULL CHECK (quantity > 0),
  price_per_unit numeric(12, 2) NOT NULL CHECK (price_per_unit >= 0),
  line_total numeric(14, 2) GENERATED ALWAYS AS (quantity * price_per_unit) STORED
);

ALTER TABLE transactions
  ADD COLUMN IF NOT EXISTS purchase_invoice_item_id uuid UNIQUE
  REFERENCES purchase_invoice_items(id) ON DELETE CASCADE;

ALTER TABLE suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE purchase_invoice_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view suppliers" ON suppliers;
CREATE POLICY "Anyone can view suppliers"
  ON suppliers FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "Anyone can add suppliers" ON suppliers;
CREATE POLICY "Anyone can add suppliers"
  ON suppliers FOR INSERT TO anon, authenticated WITH CHECK (true);

DROP POLICY IF EXISTS "Anyone can view purchase invoices" ON purchase_invoices;
CREATE POLICY "Anyone can view purchase invoices"
  ON purchase_invoices FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "Anyone can view purchase invoice items" ON purchase_invoice_items;
CREATE POLICY "Anyone can view purchase invoice items"
  ON purchase_invoice_items FOR SELECT TO anon, authenticated USING (true);

CREATE OR REPLACE FUNCTION refresh_purchase_invoice_totals(p_invoice_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  invoice_row purchase_invoices;
  new_subtotal numeric(14, 2);
  new_tax numeric(14, 2);
BEGIN
  SELECT * INTO invoice_row FROM purchase_invoices WHERE id = p_invoice_id FOR UPDATE;
  IF invoice_row.id IS NULL THEN RAISE EXCEPTION 'Invoice pembelian tidak ditemukan'; END IF;

  SELECT COALESCE(SUM(line_total), 0) INTO new_subtotal
  FROM purchase_invoice_items WHERE purchase_invoice_id = p_invoice_id;

  new_tax := CASE
    WHEN invoice_row.tax_type = 'percent' THEN ROUND(new_subtotal * invoice_row.tax_value / 100, 2)
    ELSE invoice_row.tax_value
  END;

  UPDATE purchase_invoices
  SET subtotal = new_subtotal,
      tax_amount = new_tax,
      total_amount = new_subtotal + new_tax,
      updated_at = now()
  WHERE id = p_invoice_id;
END;
$$;

CREATE OR REPLACE FUNCTION create_purchase_invoice(
  p_supplier_id uuid,
  p_reference text,
  p_note text,
  p_tax_type text,
  p_tax_value numeric,
  p_due_date date,
  p_items jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  new_invoice_id uuid;
  item jsonb;
  item_count integer := 0;
  item_quantity integer;
  item_price numeric;
BEGIN
  IF p_tax_type NOT IN ('percent', 'nominal') OR p_tax_value < 0 THEN
    RAISE EXCEPTION 'Jenis atau nilai pajak tidak valid';
  END IF;
  IF jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'Invoice harus memiliki minimal satu produk';
  END IF;

  INSERT INTO purchase_invoices (supplier_id, reference, note, tax_type, tax_value, due_date)
  VALUES (p_supplier_id, COALESCE(p_reference, ''), COALESCE(p_note, ''), p_tax_type, p_tax_value, p_due_date)
  RETURNING id INTO new_invoice_id;

  FOR item IN SELECT value FROM jsonb_array_elements(p_items)
  LOOP
    item_quantity := (item->>'quantity')::integer;
    item_price := (item->>'price_per_unit')::numeric;
    IF item_quantity <= 0 OR item_price < 0 THEN
      RAISE EXCEPTION 'Jumlah atau harga produk tidak valid';
    END IF;
    INSERT INTO purchase_invoice_items (purchase_invoice_id, product_id, quantity, price_per_unit)
    VALUES (new_invoice_id, (item->>'product_id')::uuid, item_quantity, item_price);
    item_count := item_count + 1;
  END LOOP;

  IF item_count = 0 THEN RAISE EXCEPTION 'Invoice harus memiliki minimal satu produk'; END IF;
  PERFORM refresh_purchase_invoice_totals(new_invoice_id);
  RETURN new_invoice_id;
END;
$$;

CREATE OR REPLACE FUNCTION set_purchase_invoice_status(
  p_invoice_id uuid,
  p_status text,
  p_report_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  invoice_row purchase_invoices;
  should_apply_stock boolean;
  item_row record;
BEGIN
  IF p_status NOT IN ('pending', 'success') OR p_report_status NOT IN ('draft', 'posted') THEN
    RAISE EXCEPTION 'Status invoice tidak valid';
  END IF;

  SELECT * INTO invoice_row FROM purchase_invoices WHERE id = p_invoice_id FOR UPDATE;
  IF invoice_row.id IS NULL THEN RAISE EXCEPTION 'Invoice pembelian tidak ditemukan'; END IF;

  should_apply_stock := p_status = 'success' AND p_report_status = 'posted';
  IF invoice_row.payment_status = 'paid' AND NOT should_apply_stock THEN
    RAISE EXCEPTION 'Invoice yang sudah dibayar tidak dapat dibatalkan atau dikembalikan ke draft';
  END IF;
  IF should_apply_stock AND NOT invoice_row.stock_applied THEN
    FOR item_row IN
      SELECT product_id, SUM(quantity)::integer AS quantity
      FROM purchase_invoice_items
      WHERE purchase_invoice_id = p_invoice_id
      GROUP BY product_id
      ORDER BY product_id
    LOOP
      UPDATE products SET stock = stock + item_row.quantity, updated_at = now()
      WHERE id = item_row.product_id;
    END LOOP;
    INSERT INTO transactions (product_id, type, quantity, price_per_unit, note, reference, purchase_invoice_item_id)
    SELECT item.product_id, 'in', item.quantity, item.price_per_unit,
           'Pembelian dari ' || supplier.name, invoice_row.reference, item.id
    FROM purchase_invoice_items item
    JOIN suppliers supplier ON supplier.id = invoice_row.supplier_id
    WHERE item.purchase_invoice_id = p_invoice_id;
  ELSIF NOT should_apply_stock AND invoice_row.stock_applied THEN
    FOR item_row IN
      SELECT product_id, SUM(quantity)::integer AS quantity
      FROM purchase_invoice_items
      WHERE purchase_invoice_id = p_invoice_id
      GROUP BY product_id
      ORDER BY product_id
    LOOP
      UPDATE products SET stock = stock - item_row.quantity, updated_at = now()
      WHERE id = item_row.product_id AND stock >= item_row.quantity;
      IF NOT FOUND THEN
        RAISE EXCEPTION 'Stok tidak cukup untuk membatalkan stok masuk';
      END IF;
    END LOOP;
    DELETE FROM transactions
    WHERE purchase_invoice_item_id IN (
      SELECT id FROM purchase_invoice_items WHERE purchase_invoice_id = p_invoice_id
    );
  END IF;

  UPDATE purchase_invoices
  SET status = p_status,
      report_status = p_report_status,
      stock_applied = should_apply_stock,
      updated_at = now()
  WHERE id = p_invoice_id;
END;
$$;

CREATE OR REPLACE FUNCTION update_purchase_invoice_prices(
  p_invoice_id uuid,
  p_tax_type text,
  p_tax_value numeric,
  p_items jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  item jsonb;
  item_count integer;
  distinct_item_count integer;
  actual_item_count integer;
  item_price numeric;
BEGIN
  IF p_tax_type NOT IN ('percent', 'nominal') OR p_tax_value < 0 THEN
    RAISE EXCEPTION 'Jenis atau nilai pajak tidak valid';
  END IF;
  IF jsonb_typeof(p_items) <> 'array' THEN RAISE EXCEPTION 'Daftar harga tidak valid'; END IF;

  PERFORM 1 FROM purchase_invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice pembelian tidak ditemukan'; END IF;

  SELECT COUNT(*), COUNT(DISTINCT value->>'id')
  INTO item_count, distinct_item_count
  FROM jsonb_array_elements(p_items);
  SELECT COUNT(*) INTO actual_item_count
  FROM purchase_invoice_items WHERE purchase_invoice_id = p_invoice_id;
  IF item_count <> actual_item_count OR distinct_item_count <> actual_item_count THEN
    RAISE EXCEPTION 'Daftar harga harus memuat semua produk invoice tanpa duplikasi';
  END IF;

  FOR item IN SELECT value FROM jsonb_array_elements(p_items)
  LOOP
    item_price := (item->>'price_per_unit')::numeric;
    IF item_price < 0 THEN RAISE EXCEPTION 'Harga tidak boleh kurang dari nol'; END IF;
    UPDATE purchase_invoice_items
    SET price_per_unit = item_price
    WHERE id = (item->>'id')::uuid AND purchase_invoice_id = p_invoice_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'Produk invoice tidak ditemukan'; END IF;
    UPDATE transactions
    SET price_per_unit = item_price, updated_at = now()
    WHERE purchase_invoice_item_id = (item->>'id')::uuid;
  END LOOP;

  UPDATE purchase_invoices SET tax_type = p_tax_type, tax_value = p_tax_value WHERE id = p_invoice_id;
  PERFORM refresh_purchase_invoice_totals(p_invoice_id);
END;
$$;

CREATE OR REPLACE FUNCTION set_purchase_invoice_payment_status(
  p_invoice_id uuid,
  p_payment_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  invoice_row purchase_invoices;
BEGIN
  IF p_payment_status NOT IN ('unpaid', 'paid') THEN RAISE EXCEPTION 'Status pembayaran tidak valid'; END IF;
  SELECT * INTO invoice_row FROM purchase_invoices WHERE id = p_invoice_id FOR UPDATE;
  IF invoice_row.id IS NULL THEN RAISE EXCEPTION 'Invoice pembelian tidak ditemukan'; END IF;
  IF p_payment_status = 'paid' AND invoice_row.report_status <> 'posted' THEN
    RAISE EXCEPTION 'Invoice harus diposting sebelum ditandai lunas';
  END IF;

  UPDATE purchase_invoices
  SET payment_status = p_payment_status,
      paid_at = CASE WHEN p_payment_status = 'paid' THEN now() ELSE NULL END,
      updated_at = now()
  WHERE id = p_invoice_id;
END;
$$;

CREATE OR REPLACE FUNCTION update_transaction(
  p_transaction_id uuid,
  p_quantity integer,
  p_price_per_unit numeric,
  p_note text DEFAULT '',
  p_reference text DEFAULT ''
)
RETURNS transactions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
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
  IF old_tx.purchase_invoice_item_id IS NOT NULL THEN
    RAISE EXCEPTION 'Transaksi invoice pembelian hanya dapat diedit dari laporan pembelian';
  END IF;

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

GRANT EXECUTE ON FUNCTION create_purchase_invoice(uuid, text, text, text, numeric, date, jsonb) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION set_purchase_invoice_status(uuid, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION update_purchase_invoice_prices(uuid, text, numeric, jsonb) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION set_purchase_invoice_payment_status(uuid, text) TO anon, authenticated;
REVOKE EXECUTE ON FUNCTION update_transaction(uuid, integer, numeric, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION update_transaction(uuid, integer, numeric, text, text) TO authenticated;

NOTIFY pgrst, 'reload schema';
