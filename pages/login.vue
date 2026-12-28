<template>
  <UContainer class="auth-shell animate-slide-up">
    <UCard class="auth-card">
      <div class="brand-block">
        <div class="brand-icon" aria-hidden="true">SV</div>
        <div>
          <div class="brand-title">Sarang Vapers</div>
          <div class="brand-subtitle">{{ isRegistering ? 'Buat akun untuk mulai menggunakan sistem inventaris' : 'Masuk untuk mengakses sistem inventaris' }}</div>
        </div>
      </div>

      <div class="auth-highlight">
        <span class="auth-pill">Manajemen inventaris</span>
        <span class="auth-pill">Akses aman</span>
      </div>

      <form @submit.prevent="handleSubmit" class="auth-form">
        <UFormField v-if="isRegistering" label="Nama lengkap" class="auth-field">
          <UInput v-model="form.fullName" type="text" placeholder="Nama Anda" autocomplete="name" required :disabled="loading" class="auth-input" />
        </UFormField>

        <UFormField label="Email" class="auth-field">
          <UInput v-model="form.email" type="email" placeholder="nama@perusahaan.com" autocomplete="email" required :disabled="loading" class="auth-input" />
        </UFormField>

        <UFormField label="Password" class="auth-field">
          <UInput v-model="form.password" type="password" :placeholder="isRegistering ? 'Minimal 6 karakter' : 'Masukkan password'" :autocomplete="isRegistering ? 'new-password' : 'current-password'" minlength="6" required :disabled="loading" class="auth-input" />
        </UFormField>

        <UFormField v-if="isRegistering" label="Konfirmasi password" class="auth-field">
          <UInput v-model="form.passwordConfirmation" type="password" placeholder="Ulangi password" autocomplete="new-password" minlength="6" required :disabled="loading" class="auth-input" />
        </UFormField>

        <div
          v-if="message"
          class="auth-alert"
          :class="{ 'auth-alert-error': messageType === 'error', 'auth-alert-success': messageType === 'success' }"
          role="status"
          aria-live="polite"
        >
          {{ message }}
        </div>

        <button type="submit" class="btn btn-primary auth-submit" :disabled="loading">
          {{ loading ? 'Memproses...' : isRegistering ? 'Buat akun' : 'Masuk' }}
        </button>

        <button type="button" class="btn btn-ghost auth-toggle" :disabled="loading" @click="toggleRegister">
          {{ isRegistering ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar' }}
        </button>
      </form>
      <p class="auth-footnote">Dengan melanjutkan, pastikan Anda menggunakan email yang dapat diakses untuk konfirmasi akun.</p>
    </UCard>
  </UContainer>
</template>

<script setup lang="ts">
definePageMeta({ layout: 'auth' })
const supabase = useSupabaseClient()
const user = useSupabaseUser()
const router = useRouter()

const form = ref({ fullName: '', email: '', password: '', passwordConfirmation: '' })
const isRegistering = ref(false)
const loading = ref(false)
const completingAuth = ref(false)
const message = ref('')
const messageType = ref<'success' | 'error'>('success')

watch(user, async (value) => {
  if (!value || completingAuth.value) return

  if (useRuntimeConfig().public.initialSuperAdminSetupEnabled) {
    completingAuth.value = true
    try {
      const { data } = await supabase.auth.getSession()
      if (data.session) {
        const result = await setupInitialSuperAdmin(data.session.access_token)
        if (result.promoted) await supabase.auth.refreshSession()
      }
    } finally {
      completingAuth.value = false
    }
  }

  await router.replace('/')
}, { immediate: true })

async function handleSubmit() {
  message.value = ''

  try {
    const runtimeConfig = useRuntimeConfig()
    if (!runtimeConfig.public.supabaseUrl || !runtimeConfig.public.supabaseKey) {
      throw new Error('Konfigurasi Supabase belum tersedia. Periksa SUPABASE_URL dan SUPABASE_KEY pada file .env.')
    }

    if (isRegistering.value) {
      const fullName = form.value.fullName.trim()
      const email = form.value.email.trim().toLowerCase()
      if (!fullName) {
        throw new Error('Nama lengkap wajib diisi.')
      }
      if (!email) {
        throw new Error('Email wajib diisi.')
      }
      if (form.value.password.length < 6) {
        throw new Error('Password minimal 6 karakter.')
      }
      if (form.value.password !== form.value.passwordConfirmation) {
        throw new Error('Konfirmasi password tidak sama.')
      }

      loading.value = true
      completingAuth.value = true
      messageType.value = 'success'
      message.value = 'Mendaftarkan akun ke Supabase...'

      const { data, error } = await withTimeout(
        supabase.auth.signUp({
          email,
          password: form.value.password,
          options: {
            emailRedirectTo: new URL('/login', window.location.origin).toString(),
            data: { full_name: fullName },
          },
        }),
        15000,
      )

      if (error) throw error
      
      const isAlreadyRegistered =
        data.user && Array.isArray(data.user.identities) && data.user.identities.length === 0

      if (isAlreadyRegistered) {
        messageType.value = 'error'
        message.value = 'Email ini sudah terdaftar. Silakan masuk, atau gunakan "Lupa password" jika lupa kata sandi.'
        form.value.password = ''
        return
      }
      let isInitialSuperAdmin = false
      let bootstrapFailed = false
      if (data.session && runtimeConfig.public.initialSuperAdminSetupEnabled) {
        const result = await setupInitialSuperAdmin(data.session.access_token)
        isInitialSuperAdmin = result.promoted
        bootstrapFailed = Boolean(result.failed)
        if (isInitialSuperAdmin) await supabase.auth.refreshSession()
      }
      messageType.value = 'success'
      message.value = isInitialSuperAdmin
        ? 'Akun pertama berhasil dibuat sebagai Super Admin.'
        : bootstrapFailed
          ? 'Akun berhasil dibuat dan login, tetapi setup Super Admin pertama gagal. Periksa konfigurasi server.'
          : data.session
          ? 'Akun berhasil dibuat. Anda akan diarahkan ke dashboard.'
          : 'Akun berhasil dibuat. Buka email konfirmasi yang kami kirim sebelum masuk.'
      form.value.password = ''
      form.value.passwordConfirmation = ''
      if (data.session) await router.replace('/')
    } else {
      loading.value = true
      completingAuth.value = true
      const { data, error } = await supabase.auth.signInWithPassword({
        email: form.value.email.trim().toLowerCase(),
        password: form.value.password,
      })
      if (error) throw error
      let isInitialSuperAdmin = false
      let bootstrapFailed = false
      if (data.session && useRuntimeConfig().public.initialSuperAdminSetupEnabled) {
        const result = await setupInitialSuperAdmin(data.session.access_token)
        isInitialSuperAdmin = result.promoted
        bootstrapFailed = Boolean(result.failed)
        if (isInitialSuperAdmin) await supabase.auth.refreshSession()
      }
      messageType.value = bootstrapFailed ? 'error' : 'success'
      message.value = bootstrapFailed
        ? 'Login berhasil, tetapi setup Super Admin pertama gagal. Periksa konfigurasi server atau hubungi administrator.'
        : isInitialSuperAdmin
        ? 'Login berhasil. Akun ini telah menjadi Super Admin pertama.'
        : 'Login berhasil.'
    }
  } catch (error: unknown) {
    messageType.value = 'error'
    message.value = getAuthErrorMessage(error)
  } finally {
    loading.value = false
    completingAuth.value = false
    if (user.value) await router.replace('/')
  }
}

async function setupInitialSuperAdmin(accessToken: string): Promise<{ promoted: boolean; failed?: boolean }> {
  try {
    return await $fetch<{ promoted: boolean }>('/api/setup/initial-superadmin', {
      method: 'POST',
      headers: { Authorization: `Bearer ${accessToken}` },
    })
  } catch {
    return { promoted: false, failed: true }
  }
}

async function withTimeout<T>(promise: Promise<T>, timeoutMs: number) {
  let timeoutId: ReturnType<typeof setTimeout> | undefined
  const timeout = new Promise<never>((_, reject) => {
    timeoutId = setTimeout(() => reject(new Error('Permintaan terlalu lama. Periksa koneksi internet atau pengaturan email Supabase.')), timeoutMs)
  })

  try {
    return await Promise.race([promise, timeout])
  } finally {
    if (timeoutId) clearTimeout(timeoutId)
  }
}

function getAuthErrorMessage(error: unknown) {
  if (typeof error === 'string' && error.trim()) return error
  if (error && typeof error === 'object') {
    const details = error as { message?: unknown; error_description?: unknown; msg?: unknown; status?: unknown }
    if (details.status === 429) return 'Terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.'
    const detail = details.message || details.error_description || details.msg
    if (typeof detail === 'string' && detail.trim()) {
      const normalized = detail.toLowerCase()
      if (normalized.includes('redirect') || normalized.includes('not allowed')) {
        return 'Alamat pengalihan email belum diizinkan. Tambahkan URL aplikasi dan /login ke Supabase Authentication > URL Configuration.'
      }
      if (normalized.includes('signups not allowed') || normalized.includes('signup is disabled')) {
        return 'Pendaftaran email belum diaktifkan. Aktifkan Email provider dan pendaftaran pengguna di pengaturan Supabase.'
      }
      if (normalized.includes('invalid login credentials')) return 'Email atau password salah.'
      if (normalized.includes('email not confirmed')) return 'Email belum dikonfirmasi. Periksa kotak masuk atau folder spam.'
      return detail
    }
  }
  return 'Tidak dapat terhubung ke layanan autentikasi. Periksa koneksi internet dan coba lagi.'
}

function toggleRegister() {
  isRegistering.value = !isRegistering.value
  message.value = ''
  form.value.fullName = ''
  form.value.email = ''
  form.value.password = ''
  form.value.passwordConfirmation = ''
}
</script>

<style scoped>
.auth-shell {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px;
  background:
    radial-gradient(circle at top left, rgba(0, 204, 255, 0.16), transparent 28%),
    radial-gradient(circle at bottom right, rgba(0, 255, 136, 0.14), transparent 30%),
    var(--bg-900);
}
.auth-card {
  width: 100%;
  max-width: 460px;
  padding: 28px;
  border-radius: var(--radius-xl);
  background: linear-gradient(145deg, rgba(8, 13, 26, 0.95), rgba(15, 23, 40, 0.95));
  border: 1px solid rgba(0, 204, 255, 0.2);
  box-shadow: 0 20px 60px rgba(0, 0, 0, 0.35), inset 0 1px 0 rgba(255, 255, 255, 0.03);
}
.brand-block {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 16px;
}
.brand-icon {
  width: 50px;
  height: 50px;
  border-radius: 14px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, rgba(0,255,136,0.18), rgba(0,204,255,0.2));
  color: var(--neon-cyan);
  font-weight: 800;
  font-size: 18px;
  box-shadow: 0 0 18px rgba(0, 204, 255, 0.16);
}
.brand-title {
  font-family: var(--font-display);
  font-weight: 700;
  color: var(--text-primary);
  letter-spacing: 0.04em;
}
.brand-subtitle {
  font-size: 12px;
  color: var(--text-secondary);
}

.auth-shell {
  background:
    radial-gradient(circle at top left, rgba(0, 204, 255, 0.16), rgba(0, 204, 255, 0) 28%),
    radial-gradient(circle at bottom right, rgba(0, 255, 136, 0.14), rgba(0, 255, 136, 0) 30%),
    var(--bg-900);
}
.auth-highlight {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
  margin-bottom: 18px;
}
.auth-pill {
  padding: 6px 10px;
  border-radius: 999px;
  background: rgba(0, 204, 255, 0.08);
  border: 1px solid rgba(0, 204, 255, 0.16);
  color: var(--neon-cyan);
  font-size: 11px;
  font-weight: 600;
  letter-spacing: 0.04em;
  text-transform: uppercase;
}
.auth-form { display: flex; flex-direction: column; gap: 12px; }
.auth-field :deep(label) {
  color: var(--text-secondary);
  font-size: 11px;
  text-transform: uppercase;
  letter-spacing: 0.08em;
  margin-bottom: 6px;
}
.auth-input :deep(input) {
  border-radius: 12px !important;
  padding: 12px 14px;
  background: rgba(255, 255, 255, 0.03);
  border: 1px solid rgba(0, 204, 255, 0.2);
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.03);
}
.auth-input :deep(input:focus) {
  color: var(--text-primary);
  border-color: var(--neon-cyan);
  box-shadow: 0 0 0 3px rgba(0, 204, 255, 0.14);
}
.auth-alert {
  margin-top: 2px;
  padding: 10px 12px;
  border: 1px solid transparent;
  border-radius: 10px;
  font-size: 13px;
  line-height: 1.4;
}
.auth-alert-error {
  border-color: rgba(255, 95, 95, .35);
  background: rgba(255, 95, 95, .12);
  color: #ff8f8f;
}
.auth-alert-success {
  border-color: rgba(0, 255, 136, .35);
  background: rgba(0, 255, 136, .08);
  color: var(--neon-green);
}
.auth-submit {
  width: 100%;
  margin-top: 4px;
  border-radius: 12px;
  font-weight: 700;
  padding: 12px 16px;
}
.auth-toggle {
  width: 100%;
  border-radius: 12px;
  padding: 10px 16px;
}
.auth-footnote {
  margin-top: 18px;
  color: var(--text-muted);
  font-size: 12px;
  line-height: 1.5;
  text-align: center;
}
@media (max-width: 480px) {
  .auth-shell { padding: 16px; }
  .auth-card { padding: 22px 18px; }
  .brand-title { font-size: 14px; }
  .brand-subtitle { max-width: 240px; }
}
</style>
