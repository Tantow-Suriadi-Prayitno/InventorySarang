import { createClient } from '@supabase/supabase-js'
import { getSupabaseAdminConfig } from '../../utils/supabase-admin-config'

export default defineEventHandler(async (event) => {
  const config = useRuntimeConfig()
  const authorization = getHeader(event, 'authorization')
  const token = authorization?.replace(/^Bearer\s+/i, '')

  if (!token) {
    throw createError({ statusCode: 401, statusMessage: 'Silakan masuk terlebih dahulu.' })
  }

  const allowedEmail = String(config.initialSuperAdminEmail || '').trim().toLowerCase()
  if (!allowedEmail) return { promoted: false }

  const { supabaseUrl, supabaseKey, serviceKey } = getSupabaseAdminConfig()

  const authClient = createClient(supabaseUrl, supabaseKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  })
  const adminClient = createClient(supabaseUrl, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  })

  const { data: authData, error: authError } = await authClient.auth.getUser(token)
  const authenticatedUser = authData.user
  if (authError || !authenticatedUser) {
    throw createError({ statusCode: 401, statusMessage: 'Sesi login tidak valid. Silakan masuk kembali.' })
  }

  if (
    authenticatedUser.email?.trim().toLowerCase() !== allowedEmail ||
    !authenticatedUser.email_confirmed_at
  ) {
    return { promoted: false }
  }

  const pageSize = 1000
  for (let page = 1; ; page += 1) {
    const { data, error } = await adminClient.auth.admin.listUsers({ page, perPage: pageSize })
    if (error) {
      throw createError({ statusCode: 502, statusMessage: 'Tidak dapat memeriksa role akun pada Supabase.' })
    }

    const hasExistingSuperAdmin = data.users.some(user => user.app_metadata?.role === 'SuperAdmin')
    if (hasExistingSuperAdmin) return { promoted: false }
    if (data.users.length < pageSize) break
  }

  const { error: updateError } = await adminClient.auth.admin.updateUserById(authenticatedUser.id, {
    app_metadata: { ...authenticatedUser.app_metadata, role: 'SuperAdmin' },
  })
  if (updateError) {
    throw createError({ statusCode: 502, statusMessage: 'Role Super Admin pertama gagal disimpan. Coba masuk kembali.' })
  }

  return { promoted: true }
})
