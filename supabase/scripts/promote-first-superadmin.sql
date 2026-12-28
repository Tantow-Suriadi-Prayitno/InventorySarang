-- Bootstrap the first trusted Super Admin for this Supabase project.
-- Run once from Supabase Dashboard > SQL Editor after creating and confirming the account.
-- Replace the placeholder below with the exact email address of that account.
-- This script refuses to run when a trusted SuperAdmin already exists.

DO $$
DECLARE
  target_email text := lower('GANTI_DENGAN_EMAIL_AKUN');
  target_user_id uuid;
  existing_superadmins integer;
BEGIN
  IF target_email = 'ganti_dengan_email_akun' OR target_email = '' THEN
    RAISE EXCEPTION 'Edit target_email dan masukkan email akun yang akan dijadikan Super Admin.';
  END IF;

  SELECT count(*)
    INTO existing_superadmins
    FROM auth.users
   WHERE raw_app_meta_data ->> 'role' = 'SuperAdmin';

  IF existing_superadmins > 0 THEN
    RAISE EXCEPTION 'Super Admin sudah tersedia. Ubah role akun melalui halaman Permission.';
  END IF;

  SELECT id
    INTO target_user_id
    FROM auth.users
   WHERE lower(email) = target_email
     AND email_confirmed_at IS NOT NULL;

  IF target_user_id IS NULL THEN
    RAISE EXCEPTION 'Akun tidak ditemukan atau email belum dikonfirmasi: %', target_email;
  END IF;

  UPDATE auth.users
     SET raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
                            || jsonb_build_object('role', 'SuperAdmin')
   WHERE id = target_user_id;

  RAISE NOTICE 'Role SuperAdmin diberikan kepada %. Logout lalu login kembali agar token diperbarui.', target_email;
END;
$$;
