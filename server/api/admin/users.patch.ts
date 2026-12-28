import { createClient } from '@supabase/supabase-js'
import { getSupabaseAdminConfig } from '../../utils/supabase-admin-config'

export default defineEventHandler(async (event) => {
  const authHeader = getHeader(event, 'authorization')
  const token = authHeader?.replace(/^Bearer\s+/i, '')
  const body = await readBody<{ userId?: string; role?: 'SuperAdmin' | 'Admin' | 'Staff' }>(event)
  if (!token) throw createError({ statusCode: 401, statusMessage: 'Silakan masuk terlebih dahulu.' })
  if (!body.userId || !['SuperAdmin', 'Admin', 'Staff'].includes(body.role || '')) {
    throw createError({ statusCode: 400, statusMessage: 'Pilih akun dan role yang valid.' })
  }

  const { supabaseUrl, supabaseKey, serviceKey } = getSupabaseAdminConfig()
  const supabase = createClient(supabaseUrl, supabaseKey)
  const admin = createClient(supabaseUrl, serviceKey)
  const { data: authUser, error: authError } = await supabase.auth.getUser(token)
  if (authError || authUser.user?.app_metadata?.role !== 'SuperAdmin') {
    throw createError({ statusCode: 403, statusMessage: 'Hanya Super Admin yang dapat mengelola role.' })
  }

  const { data: target, error: targetError } = await admin.auth.admin.getUserById(body.userId)
  if (targetError) throw createError({ statusCode: 500, statusMessage: targetError.message })
  if (!target.user) throw createError({ statusCode: 404, statusMessage: 'Akun tidak ditemukan.' })

  const { data, error } = await admin.auth.admin.updateUserById(body.userId, {
    app_metadata: { ...target.user.app_metadata, role: body.role },
  })
  if (error) throw createError({ statusCode: 500, statusMessage: error.message })
  return { id: data.user.id, email: data.user.email, role: body.role }
})
