ALTER TABLE public.transaction_logs
  ADD COLUMN IF NOT EXISTS changed_by_email text;

CREATE OR REPLACE FUNCTION public.set_transaction_log_actor_email()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_temp
AS $$
BEGIN
  IF NEW.changed_by_email IS NULL AND NEW.changed_by IS NOT NULL THEN
    NEW.changed_by_email := COALESCE(
      auth.jwt() ->> 'email',
      (SELECT users.email FROM auth.users AS users WHERE users.id = NEW.changed_by)
    );
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS set_transaction_log_actor_email ON public.transaction_logs;
CREATE TRIGGER set_transaction_log_actor_email
  BEFORE INSERT ON public.transaction_logs
  FOR EACH ROW
  EXECUTE FUNCTION public.set_transaction_log_actor_email();

UPDATE public.transaction_logs AS logs
SET changed_by_email = users.email
FROM auth.users AS users
WHERE logs.changed_by = users.id
  AND logs.changed_by_email IS NULL;

NOTIFY pgrst, 'reload schema';
