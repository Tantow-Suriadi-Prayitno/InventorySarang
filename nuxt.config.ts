const manifestPath = new URL('./.nuxt/manifest/meta/dev.json', import.meta.url).pathname.replace(/^\/([A-Za-z]):\//, '$1:/')
const runtimeEnv = (globalThis as typeof globalThis & { process?: { env?: Record<string, string | undefined> } }).process?.env ?? {}
const supabaseUrl = import.meta.env.SUPABASE_URL || import.meta.env.VITE_SUPABASE_URL || runtimeEnv.NUXT_PUBLIC_SUPABASE_URL || runtimeEnv.SUPABASE_URL || runtimeEnv.VITE_SUPABASE_URL || ''
const supabaseKey = import.meta.env.SUPABASE_KEY || import.meta.env.VITE_SUPABASE_ANON_KEY || runtimeEnv.NUXT_PUBLIC_SUPABASE_KEY || runtimeEnv.SUPABASE_KEY || runtimeEnv.VITE_SUPABASE_ANON_KEY || ''

export default defineNuxtConfig({
  compatibilityDate: '2024-04-03',
  devtools: { enabled: false },
  modules: ['@nuxt/ui', '@nuxtjs/supabase', '@vueuse/nuxt'],
  supabase: {
    url: supabaseUrl,
    key: supabaseKey,
    redirect: false,
  },
  runtimeConfig: {
    supabaseServiceKey: '',
    initialSuperAdminEmail: '',
    inventoryNotificationOwnerEmail: '',
    inventoryNotificationFromEmail: '',
    resendApiKey: '',
    public: {
      supabaseUrl,
      supabaseKey,
      initialSuperAdminSetupEnabled: false,
    },
  },
  nitro: {
    tasks: {
      'inventory:daily-low-stock': {
        description: 'Kirim laporan stok harian ke owner',
        handler: './server/tasks/inventory/daily-low-stock.ts',
      },
    },
    scheduledTasks: {
      '0 16 * * *': 'inventory:daily-low-stock',
    },
  },
  css: ['~/assets/css/main.css'],
  app: {
    head: {
      title: 'Sarang Vapers — Manajemen Inventaris',
      meta: [
        { name: 'viewport', content: 'width=device-width, initial-scale=1' },
        { name: 'theme-color', content: '#080d1a' },
        { name: 'description', content: 'Sistem manajemen inventaris, produk, dan transaksi Sarang Vapers.' },
      ],
      link: [
        { rel: 'preconnect', href: 'https://fonts.googleapis.com' },
        { rel: 'stylesheet', href: 'https://fonts.googleapis.com/css2?family=Orbitron:wght@400;600;700;900&family=Inter:wght@300;400;500;600&display=swap' },
      ],
    },
  },
})

