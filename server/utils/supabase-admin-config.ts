export function getSupabaseAdminConfig() {
  const config = useRuntimeConfig()
  const serviceKey = config.supabaseServiceKey
    || process.env.SUPABASE_SERVICE_ROLE_KEY
    || process.env.SUPABASE_SERVICE_KEY
    || ''

  if (!config.public.supabaseUrl || !config.public.supabaseKey) {
    throw createError({
      statusCode: 503,
      statusMessage: 'Konfigurasi URL dan public key Supabase belum lengkap pada server.',
    })
  }

  if (!serviceKey) {
    throw createError({
      statusCode: 503,
      statusMessage: 'Service-role key belum dikonfigurasi pada server. Tambahkan NUXT_SUPABASE_SERVICE_KEY ke .env atau environment hosting, lalu restart server.',
    })
  }

  if (serviceKey.startsWith('sb_publishable_') || serviceKey.startsWith('sb_secret_')) {
    throw createError({
      statusCode: 503,
      statusMessage: 'Key pada NUXT_SUPABASE_SERVICE_KEY bukan JWT service_role. Untuk Supabase Auth Admin, gunakan Legacy API key service_role dari project yang sama, bukan publishable key atau sb_secret key.',
    })
  }

  const tokenParts = serviceKey.split('.')
  let tokenRole: unknown
  if (tokenParts.length === 3) {
    try {
      const payload = Buffer.from(tokenParts[1], 'base64url').toString('utf8')
      tokenRole = JSON.parse(payload).role
    } catch {
      tokenRole = undefined
    }
  }

  if (tokenRole !== 'service_role') {
    throw createError({
      statusCode: 503,
      statusMessage: 'Key pada NUXT_SUPABASE_SERVICE_KEY bukan JWT service_role yang valid untuk Supabase Auth Admin. Gunakan Legacy API key service_role dari project yang sama.',
    })
  }

  return {
    supabaseUrl: config.public.supabaseUrl,
    supabaseKey: config.public.supabaseKey,
    serviceKey,
  }
}
