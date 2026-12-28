CREATE OR REPLACE FUNCTION log_transaction_creation()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO transaction_logs (transaction_id, action, changed_by, old_data, new_data)
  VALUES (NEW.id, 'created', auth.uid(), NULL, to_jsonb(NEW));
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_transaction_created_log ON transactions;
CREATE TRIGGER on_transaction_created_log
  AFTER INSERT ON transactions
  FOR EACH ROW EXECUTE FUNCTION log_transaction_creation();
