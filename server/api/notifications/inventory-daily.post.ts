import { createClient } from '@supabase/supabase-js'
import { getSupabaseAdminConfig } from '../../utils/supabase-admin-config'
import { sendDailyInventoryNotification } from '../../utils/inventory-notification'

export default defineEventHandler(async (event) => {
  const authHeader = getHeader(event, 'authorization')
  const token = authHeader?.replace(/^Bearer\s+/i, '')
  if (!token) throw createError({ statusCode: 401, statusMessage: 'Silakan masuk terlebih dahulu.' })

  const { supabaseUrl, supabaseKey } = getSupabaseAdminConfig()
  const supabase = createClient(supabaseUrl, supabaseKey)
  const { data, error } = await supabase.auth.getUser(token)
  if (error || !data.user || data.user.app_metadata?.role !== 'SuperAdmin') {
    throw createError({ statusCode: 403, statusMessage: 'Hanya Super Admin yang dapat mengirim laporan stok.' })
  }

  return sendDailyInventoryNotification()
})
