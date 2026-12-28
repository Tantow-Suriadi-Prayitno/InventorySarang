<template>
  <div class="permission-page animate-slide-up">
    <section class="page-intro">
      <div>
        <span class="eyebrow">Akses & keamanan</span>
        <h2 class="page-heading">Manajemen Permission</h2>
        <p class="muted">Kelola akun terdaftar dan atur role akses aplikasi.</p>
      </div>
      <div class="active-role">
        <span class="dot dot-green"></span>
        <div>
          <span class="active-role-label">Role Anda</span>
          <strong>{{ getRoleLabel(currentRole) }}</strong>
        </div>
      </div>
    </section>

    <UCard v-if="canEditPermissions()" class="card-surface account-card">
      <div class="section-header">
        <div class="section-heading">
          <div class="section-icon" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8">
              <path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2" />
              <circle cx="9" cy="7" r="4" />
              <path d="M20 8v6m3-3h-6" />
            </svg>
          </div>
          <div>
            <h3 class="section-title">Akun Supabase</h3>
            <p class="muted">Daftar akun yang terdaftar pada proyek Supabase ini.</p>
          </div>
        </div>
        <div class="account-toolbar">
          <label class="search-box">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
              <circle cx="11" cy="11" r="7" />
              <path d="m20 20-4-4" />
            </svg>
            <input v-model="searchQuery" type="search" placeholder="Cari nama atau email..." aria-label="Cari akun" />
          </label>
          <button type="button" class="btn btn-ghost btn-sm" :disabled="usersLoading" @click="loadUsers">
            {{ usersLoading ? 'Memuat...' : 'Muat ulang' }}
          </button>
        </div>
      </div>

      <div v-if="usersError" class="users-error" role="alert">{{ usersError }}</div>

      <div class="account-summary" aria-label="Ringkasan akun">
        <div class="summary-item">
          <span class="summary-label">Total akun</span>
          <strong>{{ usersLoaded ? managedUsers.length : '—' }}</strong>
        </div>
        <div v-for="summary in roleSummaries" :key="summary.role" class="summary-item">
          <span class="summary-label">{{ getRoleLabel(summary.role) }}</span>
          <strong :class="`role-text-${summary.role.toLowerCase()}`">{{ usersLoaded ? summary.count : '—' }}</strong>
        </div>
      </div>

      <div class="table-wrap account-table-wrap">
        <table class="account-table">
          <thead>
            <tr>
              <th>Akun</th>
              <th>Role akses</th>
              <th>Bergabung</th>
              <th class="action-column">Ubah role</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="usersLoading && !managedUsers.length">
              <td colspan="4" class="table-state">
                <span class="loading-indicator"></span>
                Mengambil daftar akun dari Supabase...
              </td>
            </tr>
            <tr v-else-if="usersError && !managedUsers.length">
              <td colspan="4" class="table-state">Daftar akun tidak dapat dimuat. Periksa konfigurasi dan coba muat ulang.</td>
            </tr>
            <tr v-else-if="usersLoaded && !filteredUsers.length">
              <td colspan="4" class="table-state">
                {{ managedUsers.length ? 'Tidak ada akun yang cocok dengan pencarian.' : 'Belum ada akun untuk ditampilkan.' }}
              </td>
            </tr>
            <tr v-for="account in filteredUsers" :key="account.id">
              <td>
                <div class="account-identity">
                  <span class="account-avatar">{{ getInitials(account.full_name, account.email) }}</span>
                  <span class="account-details">
                    <strong>{{ account.full_name || 'Nama belum diatur' }}</strong>
                    <span>{{ account.email || 'Email tidak tersedia' }}</span>
                  </span>
                  <span v-if="account.id === currentUser?.id" class="you-badge">Anda</span>
                </div>
              </td>
              <td>
                <span class="role-badge" :class="`role-badge-${account.role.toLowerCase()}`">
                  <span class="role-dot"></span>
                  {{ getRoleLabel(account.role) }}
                </span>
              </td>
              <td class="date-cell">{{ formatCreatedAt(account.created_at) }}</td>
              <td class="action-column">
                <div class="role-actions">
                  <select
                    v-model="roleDrafts[account.id]"
                    class="role-select"
                    :aria-label="`Role baru untuk ${account.email || account.full_name || 'akun'}`"
                    :disabled="savingUserId === account.id"
                  >
                    <option v-for="availableRole in roles" :key="availableRole" :value="availableRole">
                      {{ getRoleLabel(availableRole) }}
                    </option>
                  </select>
                  <button
                    type="button"
                    class="btn btn-primary btn-sm"
                    :disabled="savingUserId === account.id || roleDrafts[account.id] === account.role"
                    @click="saveUserRole(account)"
                  >
                    {{ savingUserId === account.id ? 'Menyimpan...' : 'Simpan' }}
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <div class="table-footer">
        <span v-if="usersLoaded">Menampilkan <strong>{{ filteredUsers.length }}</strong> dari <strong>{{ managedUsers.length }}</strong> akun</span>
        <span v-else>Daftar akun dimuat setelah sesi admin terverifikasi.</span>
        <span class="secure-note"><span class="dot dot-green"></span> Hanya Super Admin yang dapat mengubah role</span>
      </div>
    </UCard>

    <RoleGate :allowed="canEditPermissions()">
      <UCard class="card-surface matrix-card">
        <div class="section-heading matrix-heading">
          <div class="section-icon" aria-hidden="true">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8">
              <path d="M4 5h16M4 12h16M4 19h16" />
              <path d="M9 3v4m6 3v4m-6 3v4" />
            </svg>
          </div>
          <div>
            <h3 class="section-title">Matriks permission</h3>
            <p class="muted">Ringkasan akses fitur berdasarkan role.</p>
          </div>
        </div>
        <div class="table-wrap">
          <table class="permission-table">
            <thead>
              <tr>
                <th>Permission</th>
                <th>Deskripsi</th>
                <th v-for="role in roles" :key="role">{{ getRoleLabel(role) }}</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="rule in permissionMatrix" :key="rule.key">
                <td>{{ rule.label }}</td>
                <td class="muted">{{ rule.description }}</td>
                <td v-for="role in roles" :key="`${rule.key}-${role}`" style="text-align: center;">
                  <UCheckbox
                    :model-value="rule.allowedRoles.includes(role)"
                    disabled
                  />
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </UCard>
    </RoleGate>

    <Teleport to="body">
      <Transition name="role-toast">
        <div v-if="usersMessage" class="role-toast" role="status" aria-live="polite">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <path d="m5 12 4 4L19 6" />
          </svg>
          <span>{{ usersMessage }}</span>
          <button class="toast-close" type="button" aria-label="Tutup notifikasi" @click="clearSuccessToast">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
              <path d="m18 6-12 12M6 6l12 12" />
            </svg>
          </button>
        </div>
      </Transition>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import type { RoleName } from '~/composables/usePermissionSystem'

interface ManagedUser {
  id: string
  email: string | null
  full_name: string | null
  role: RoleName
  created_at: string
}

const supabase = useSupabaseClient()
const currentUser = useSupabaseUser()
const { roles, role, getRoleLabel, getPermissionMatrix, canEditPermissions } = usePermissionSystem()

const currentRole = computed(() => role.value)
const permissionMatrix = ref(getPermissionMatrix())
const managedUsers = ref<ManagedUser[]>([])
const roleDrafts = ref<Record<string, RoleName>>({})
const usersLoading = ref(false)
const usersLoaded = ref(false)
const usersError = ref('')
const usersMessage = ref('')
let successToastTimer: ReturnType<typeof setTimeout> | undefined
const savingUserId = ref('')
const searchQuery = ref('')

const filteredUsers = computed(() => {
  const query = searchQuery.value.trim().toLowerCase()
  if (!query) return managedUsers.value

  return managedUsers.value.filter(account =>
    [account.full_name, account.email, getRoleLabel(account.role)]
      .some(value => value?.toLowerCase().includes(query)),
  )
})

const roleSummaries = computed(() => roles.map(item => ({
  role: item,
  count: managedUsers.value.filter(account => account.role === item).length,
})))

watch(currentRole, (value) => {
  if (import.meta.client && value === 'SuperAdmin' && !usersLoading.value && !managedUsers.value.length) {
    void loadUsers()
  }
}, { immediate: true })

async function loadUsers() {
  usersLoading.value = true
  usersError.value = ''
  clearSuccessToast()

  try {
    const accessToken = await getAccessToken()
    const users = await $fetch<ManagedUser[]>('/api/admin/users', {
      headers: { Authorization: `Bearer ${accessToken}` },
    })

    managedUsers.value = users
    roleDrafts.value = Object.fromEntries(users.map(account => [account.id, account.role]))
    usersLoaded.value = true
  } catch (error: unknown) {
    usersError.value = getErrorMessage(error, 'Gagal memuat daftar akun.')
  } finally {
    usersLoading.value = false
  }
}

async function saveUserRole(account: ManagedUser) {
  const nextRole = roleDrafts.value[account.id]
  if (!nextRole || nextRole === account.role) return

  savingUserId.value = account.id
  usersError.value = ''
  clearSuccessToast()

  try {
    const accessToken = await getAccessToken()
    const updated = await $fetch<{ id: string; email: string | null; role: RoleName }>('/api/admin/users', {
      method: 'PATCH',
      headers: { Authorization: `Bearer ${accessToken}` },
      body: { userId: account.id, role: nextRole },
    })

    account.role = updated.role
    roleDrafts.value[account.id] = updated.role

    if (account.id === currentUser.value?.id) {
      const { error } = await supabase.auth.refreshSession()
      if (error) throw error
    }
    showSuccessToast(`Role akun ${updated.email || account.email || ''} berhasil diperbarui.`)
  } catch (error: unknown) {
    usersError.value = getErrorMessage(error, 'Gagal memperbarui role akun.')
  } finally {
    savingUserId.value = ''
  }
}

function showSuccessToast(message: string) {
  clearTimeout(successToastTimer)
  usersMessage.value = message
  successToastTimer = setTimeout(clearSuccessToast, 4000)
}

function clearSuccessToast() {
  clearTimeout(successToastTimer)
  successToastTimer = undefined
  usersMessage.value = ''
}

async function getAccessToken() {
  const { data, error } = await supabase.auth.getSession()
  if (error) throw error

  const accessToken = data.session?.access_token
  if (!accessToken) throw new Error('Sesi login tidak valid. Silakan masuk kembali.')
  return accessToken
}

function getErrorMessage(error: unknown, fallback: string) {
  if (error && typeof error === 'object') {
    const details = error as {
      data?: { statusMessage?: string }
      statusMessage?: string
      message?: string
    }
    return details.data?.statusMessage || details.statusMessage || details.message || fallback
  }
  return fallback
}

function formatCreatedAt(value: string) {
  const date = new Date(value)
  return Number.isNaN(date.getTime())
    ? '-'
    : date.toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' })
}

function getInitials(fullName: string | null, email: string | null) {
  const source = fullName?.trim() || email?.trim() || '?'
  const words = source.split(/[\s@._-]+/).filter(Boolean)
  return words.length > 1
    ? `${words[0][0]}${words[1][0]}`.toUpperCase()
    : source.slice(0, 2).toUpperCase()
}

onBeforeUnmount(clearSuccessToast)

</script>

<style scoped>
.permission-page { display: flex; flex-direction: column; gap: 18px; }
.page-intro {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 20px;
  padding: 4px 2px 6px;
}
.eyebrow {
  color: var(--neon-cyan);
  font-size: 10px;
  font-weight: 700;
  letter-spacing: .16em;
  text-transform: uppercase;
}
.page-heading {
  margin: 4px 0;
  color: var(--text-primary);
  font-family: var(--font-display);
  font-size: 18px;
  font-weight: 700;
  letter-spacing: .04em;
}
.muted { color: var(--text-muted); font-size: 12px; }
.card-surface { margin-bottom: 0; }
.active-role {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 145px;
  padding: 10px 14px;
  border: 1px solid rgba(0, 255, 136, .18);
  border-radius: 12px;
  background: rgba(0, 255, 136, .04);
}
.active-role .dot { flex: 0 0 auto; }
.active-role-label { display: block; color: var(--text-muted); font-size: 10px; text-transform: uppercase; letter-spacing: .08em; }
.active-role strong { color: var(--neon-green); font-size: 13px; }
.section-header, .section-heading, .account-toolbar, .role-actions, .account-identity, .table-footer {
  display: flex;
  align-items: center;
}
.section-header { justify-content: space-between; gap: 18px; }
.section-heading { gap: 12px; }
.section-icon {
  display: grid;
  place-items: center;
  width: 40px;
  height: 40px;
  flex: 0 0 auto;
  border: 1px solid rgba(0, 204, 255, .22);
  border-radius: 11px;
  color: var(--neon-cyan);
  background: rgba(0, 204, 255, .07);
}
.section-icon svg { width: 20px; height: 20px; }
.section-title {
  margin-bottom: 4px;
  color: var(--text-primary);
  font-family: var(--font-display);
  font-size: 13px;
  font-weight: 700;
  letter-spacing: .06em;
  text-transform: uppercase;
}
.account-toolbar { gap: 10px; }
.search-box {
  display: flex;
  align-items: center;
  gap: 8px;
  width: min(270px, 42vw);
  padding: 0 11px;
  border: 1px solid var(--border-color);
  border-radius: 9px;
  background: var(--bg-800);
  color: var(--text-muted);
}
.search-box:focus-within { border-color: var(--neon-cyan); box-shadow: 0 0 0 3px rgba(0, 204, 255, .08); }
.search-box svg { width: 16px; height: 16px; flex: 0 0 auto; }
.search-box input { width: 100%; height: 38px; border: 0; outline: 0; background: transparent; color: var(--text-primary); font: inherit; font-size: 12px; }
.search-box input::placeholder { color: var(--text-muted); }
.account-summary { display: grid; grid-template-columns: repeat(4, minmax(100px, 1fr)); gap: 10px; margin: 20px 0 16px; }
.summary-item { display: flex; align-items: center; justify-content: space-between; gap: 8px; padding: 10px 13px; border: 1px solid rgba(0, 204, 255, .1); border-radius: 10px; background: rgba(8, 13, 26, .55); }
.summary-label { color: var(--text-secondary); font-size: 11px; }
.summary-item strong { color: var(--text-primary); font-family: var(--font-display); font-size: 15px; }
.summary-item .role-text-superadmin { color: var(--neon-green); }
.summary-item .role-text-admin { color: var(--neon-cyan); }
.summary-item .role-text-staff { color: var(--text-secondary); }
.account-table-wrap { border: 1px solid rgba(0, 204, 255, .1); border-radius: 11px; }
.account-table { min-width: 760px; }
.account-table thead th { padding-top: 13px; padding-bottom: 13px; background: rgba(0, 204, 255, .035); }
.account-table tbody td { height: 68px; }
.account-identity { gap: 11px; min-width: 250px; }
.account-avatar { display: grid; place-items: center; width: 36px; height: 36px; flex: 0 0 auto; border: 1px solid rgba(0, 204, 255, .2); border-radius: 50%; background: linear-gradient(135deg, rgba(0, 255, 136, .1), rgba(0, 204, 255, .12)); color: var(--neon-cyan); font-size: 11px; font-weight: 700; }
.account-details { display: flex; flex-direction: column; min-width: 0; }
.account-details strong { overflow: hidden; color: var(--text-primary); font-size: 12px; font-weight: 600; text-overflow: ellipsis; white-space: nowrap; }
.account-details > span { overflow: hidden; color: var(--text-muted); font-size: 11px; text-overflow: ellipsis; white-space: nowrap; }
.you-badge { padding: 2px 7px; border: 1px solid rgba(0, 204, 255, .2); border-radius: 99px; color: var(--neon-cyan); background: rgba(0, 204, 255, .07); font-size: 9px; }
.role-badge { display: inline-flex; align-items: center; gap: 7px; padding: 5px 9px; border: 1px solid transparent; border-radius: 99px; font-size: 11px; font-weight: 600; white-space: nowrap; }
.role-badge-superadmin { border-color: rgba(0, 255, 136, .22); color: var(--neon-green); background: rgba(0, 255, 136, .07); }
.role-badge-admin { border-color: rgba(0, 204, 255, .22); color: var(--neon-cyan); background: rgba(0, 204, 255, .07); }
.role-badge-staff { border-color: rgba(139, 163, 199, .16); color: var(--text-secondary); background: rgba(139, 163, 199, .06); }
.role-dot { width: 6px; height: 6px; border-radius: 50%; background: currentColor; }
.date-cell { color: var(--text-secondary); font-size: 12px; white-space: nowrap; }
.action-column { text-align: right !important; }
.role-actions { justify-content: flex-end; gap: 8px; }
.role-select {
  min-width: 125px;
  padding: 7px 9px;
  border: 1px solid var(--border-color);
  border-radius: 8px;
  color: var(--text-primary);
  background: var(--bg-800);
  font: inherit;
  font-size: 11px;
  outline: none;
}
.role-select:focus { border-color: var(--neon-cyan); }
.role-select:disabled { opacity: .55; cursor: wait; }
.table-state { height: 100px; color: var(--text-muted); text-align: center !important; }
.loading-indicator { display: inline-block; width: 13px; height: 13px; margin-right: 7px; border: 2px solid rgba(0, 204, 255, .2); border-top-color: var(--neon-cyan); border-radius: 50%; vertical-align: -2px; animation: spin .7s linear infinite; }
.table-footer { justify-content: space-between; gap: 12px; padding-top: 13px; color: var(--text-muted); font-size: 11px; }
.table-footer strong { color: var(--text-secondary); }
.secure-note { display: flex; align-items: center; gap: 7px; }
.secure-note .dot { width: 6px; height: 6px; }
.matrix-card { padding-top: 20px; }
.matrix-heading { margin-bottom: 14px; }
.permission-table td:nth-child(2) { min-width: 280px; }
.permission-table th:nth-child(n+3), .permission-table td:nth-child(n+3) { min-width: 110px; text-align: center; }
.role-toast {
  position: fixed;
  right: 24px;
  bottom: 24px;
  z-index: 9999;
  display: flex;
  align-items: center;
  gap: 10px;
  max-width: min(440px, calc(100vw - 32px));
  padding: 14px 16px;
  border: 1px solid var(--neon-green);
  border-radius: var(--radius-md);
  background: var(--bg-700);
  color: var(--neon-green);
  box-shadow: 0 8px 32px rgba(0, 0, 0, .4), 0 0 20px rgba(0, 255, 136, .16);
  font-size: 13px;
}
.role-toast > span { flex: 1; }
.toast-close { display: grid; place-items: center; padding: 2px; border: 0; background: transparent; color: currentColor; cursor: pointer; }
.role-toast-enter-active, .role-toast-leave-active { transition: opacity .2s ease, transform .2s ease; }
.role-toast-enter-from, .role-toast-leave-to { opacity: 0; transform: translateY(10px); }
.users-error { margin-top: 12px; padding: 10px 12px; border: 1px solid rgba(255,95,95,.35); border-radius: 8px; background: rgba(255,95,95,.12); color: #ff8f8f; font-size: 13px; }
@keyframes spin { to { transform: rotate(360deg); } }
@media (max-width: 760px) {
  .page-intro, .section-header { align-items: flex-start; flex-direction: column; }
  .active-role { align-self: stretch; }
  .account-toolbar { width: 100%; }
  .search-box { flex: 1; width: auto; }
  .account-summary { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .table-footer { align-items: flex-start; flex-direction: column; }
}
@media (max-width: 420px) {
  .page-heading { font-size: 15px; }
  .account-summary { gap: 7px; }
  .summary-item { padding: 9px; }
  .summary-label { font-size: 10px; }
}
</style>
