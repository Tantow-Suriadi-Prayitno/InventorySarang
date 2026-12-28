import { createClient, type User } from '@supabase/supabase-js'
import { getSupabaseAdminConfig } from '../../utils/supabase-admin-config'

export default defineEventHandler(async (event) => {
  const authHeader = getHeader(event, 'authorization')
  const token = authHeader?.replace(/^Bearer\s+/i, '')
  if (!token) throw createError({ statusCode: 401, statusMessage: 'Silakan masuk terlebih dahulu.' })

  const { supabaseUrl, supabaseKey, serviceKey } = getSupabaseAdminConfig()
  const supabase = createClient(supabaseUrl, supabaseKey)
  const admin = createClient(supabaseUrl, serviceKey)
  const { data: authUser, error: authError } = await supabase.auth.getUser(token)
  if (authError || !authUser.user || authUser.user.app_metadata?.role !== 'SuperAdmin') {
    throw createError({ statusCode: 403, statusMessage: 'Hanya Super Admin yang dapat mengelola role.' })
  }

  const pageSize = 1000
  const users: User[] = []
  for (let page = 1; ; page += 1) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: pageSize })
    if (error) throw createError({ statusCode: 500, statusMessage: error.message })
    users.push(...data.users)
    if (data.users.length < pageSize) break
  }

  return users
    .map(user => ({
      id: user.id,
      email: user.email,
      full_name: typeof user.user_metadata?.full_name === 'string' ? user.user_metadata.full_name : null,
      role: user.app_metadata?.role || 'Staff',
      created_at: user.created_at,
    }))
    .sort((first, second) => second.created_at.localeCompare(first.created_at))
})
