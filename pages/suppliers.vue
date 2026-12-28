<template>
  <RoleGate :allowed="canManageSuppliers()">
    <div class="animate-slide-up supplier-page">
      <div class="toolbar supplier-toolbar">
        <div>
          <h2 class="section-title">Manajemen Supplier</h2>
          <p class="muted">Kelola data distributor yang digunakan pada pembelian dan stok masuk.</p>
        </div>
        <button class="btn btn-primary" @click="openCreate">Tambah Supplier</button>
      </div>

      <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>

      <div class="card supplier-card">
        <div class="table-toolbar">
          <input v-model="search" class="input search-input" type="search" placeholder="Cari nama, telepon, atau alamat..." />
          <span class="muted">{{ filteredSuppliers.length }} supplier</span>
        </div>
        <div class="table-wrap">
          <table>
            <thead>
              <tr><th>Nama Supplier</th><th>Telepon</th><th>Alamat</th><th>Terdaftar</th><th>Aksi</th></tr>
            </thead>
            <tbody>
              <tr v-if="loading"><td colspan="5" class="empty-cell">Memuat supplier...</td></tr>
              <tr v-else-if="filteredSuppliers.length === 0"><td colspan="5" class="empty-cell">{{ search ? 'Supplier tidak ditemukan.' : 'Belum ada supplier.' }}</td></tr>
              <tr v-for="supplier in filteredSuppliers" :key="supplier.id">
                <td class="supplier-name">{{ supplier.name }}</td>
                <td>{{ supplier.phone || '—' }}</td>
                <td>{{ supplier.address || '—' }}</td>
                <td class="muted">{{ formatDate(supplier.created_at) }}</td>
                <td>
                  <div class="action-buttons">
                    <button class="btn btn-ghost btn-sm" @click="openEdit(supplier)">Edit</button>
                    <button class="btn btn-danger btn-sm" :disabled="deletingId === supplier.id" @click="removeSupplier(supplier)">
                      {{ deletingId === supplier.id ? 'Menghapus...' : 'Hapus' }}
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

      <Teleport to="body">
        <div v-if="formOpen" class="modal-overlay" @click.self="formOpen = false">
          <div class="modal-box">
            <h2 class="modal-title">{{ editingId ? 'Edit Supplier' : 'Tambah Supplier' }}</h2>
            <form @submit.prevent="saveSupplier">
              <div class="form-group modal-form-group">
                <label class="form-label">Nama Supplier *</label>
                <input v-model="form.name" class="input" required maxlength="120" placeholder="Nama distributor" />
              </div>
              <div class="form-group modal-form-group">
                <label class="form-label">Nomor Telepon</label>
                <input v-model="form.phone" class="input" type="tel" maxlength="40" placeholder="Nomor telepon" />
              </div>
              <div class="form-group modal-form-group">
                <label class="form-label">Alamat</label>
                <textarea v-model="form.address" class="input" maxlength="500" placeholder="Alamat supplier"></textarea>
              </div>
              <div v-if="formError" class="form-error" role="alert">{{ formError }}</div>
              <div class="flex justify-between modal-actions">
                <button type="button" class="btn btn-ghost" @click="formOpen = false">Batal</button>
                <button type="submit" class="btn btn-primary" :disabled="saving">
                  {{ saving ? 'Menyimpan...' : 'Simpan Supplier' }}
                </button>
              </div>
            </form>
          </div>
        </div>
      </Teleport>
    </div>
  </RoleGate>
</template>

<script setup lang="ts">
import type { Supplier } from '~/composables/useInventory'

const { getSuppliers, createSupplier, updateSupplier, deleteSupplier, formatDate } = useInventory()
const { canManageSuppliers } = usePermissionSystem()

const suppliers = ref<Supplier[]>([])
const search = ref('')
const loading = ref(true)
const saving = ref(false)
const deletingId = ref('')
const formOpen = ref(false)
const editingId = ref<string | null>(null)
const pageError = ref('')
const formError = ref('')
const form = ref({ name: '', phone: '', address: '' })

const filteredSuppliers = computed(() => {
  const term = search.value.trim().toLocaleLowerCase()
  if (!term) return suppliers.value
  return suppliers.value.filter(supplier =>
    [supplier.name, supplier.phone, supplier.address].some(value => value.toLocaleLowerCase().includes(term)),
  )
})

function openCreate() {
  editingId.value = null
  form.value = { name: '', phone: '', address: '' }
  formError.value = ''
  formOpen.value = true
}

function openEdit(supplier: Supplier) {
  editingId.value = supplier.id
  form.value = { name: supplier.name, phone: supplier.phone, address: supplier.address }
  formError.value = ''
  formOpen.value = true
}

async function saveSupplier() {
  const name = form.value.name.trim()
  if (!name) return
  if (suppliers.value.some(supplier => supplier.id !== editingId.value && supplier.name.toLocaleLowerCase() === name.toLocaleLowerCase())) {
    formError.value = 'Nama supplier sudah terdaftar.'
    return
  }

  saving.value = true
  formError.value = ''
  try {
    const payload = { ...form.value, name }
    const saved = editingId.value
      ? await updateSupplier(editingId.value, payload)
      : await createSupplier(payload)
    const index = suppliers.value.findIndex(supplier => supplier.id === saved.id)
    if (index === -1) suppliers.value.push(saved)
    else suppliers.value[index] = saved
    suppliers.value.sort((a, b) => a.name.localeCompare(b.name))
    formOpen.value = false
  } catch (error: any) {
    formError.value = error?.message || 'Supplier gagal disimpan.'
  } finally {
    saving.value = false
  }
}

async function removeSupplier(supplier: Supplier) {
  if (!window.confirm(`Hapus supplier "${supplier.name}"?`)) return
  deletingId.value = supplier.id
  pageError.value = ''
  try {
    await deleteSupplier(supplier.id)
    suppliers.value = suppliers.value.filter(item => item.id !== supplier.id)
  } catch (error: any) {
    pageError.value = error?.message || 'Supplier gagal dihapus. Supplier yang sudah digunakan invoice tidak dapat dihapus.'
  } finally {
    deletingId.value = ''
  }
}

async function loadSuppliers() {
  loading.value = true
  pageError.value = ''
  try {
    suppliers.value = await getSuppliers()
  } catch (error: any) {
    pageError.value = error?.message || 'Data supplier gagal dimuat.'
  } finally {
    loading.value = false
  }
}

onMounted(() => {
  if (canManageSuppliers()) loadSuppliers()
})
</script>

<style scoped>
.supplier-page { display: flex; flex-direction: column; gap: 16px; }
.toolbar { display: flex; align-items: center; justify-content: space-between; gap: 16px; flex-wrap: wrap; }
.supplier-toolbar { padding: 6px 4px 4px; }
.section-title { margin: 0 0 6px; color: var(--text-primary); font-family: var(--font-display); font-size: 14px; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; }
.muted, .empty-cell { color: var(--text-muted); font-size: 12px; }
.supplier-card { padding: 16px; overflow: hidden; }
.table-toolbar { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 0 0 14px; margin-bottom: 4px; border-bottom: 1px solid var(--border-color); }
.search-input { width: min(100%, 380px); }
.empty-cell { padding: 48px; text-align: center; }
.supplier-name { color: var(--text-primary); font-weight: 600; }
.action-buttons { display: flex; align-items: center; gap: 8px; padding: 4px; }
.modal-form-group { margin-top: 16px; padding: 2px; }
.modal-form-group:first-of-type { margin-top: 0; }
.modal-actions { gap: 12px; padding-top: 8px; margin-top: 16px; }
.form-error { padding: 10px 12px; margin-bottom: 14px; border: 1px solid rgba(255,95,95,.35); border-radius: 8px; background: rgba(255,95,95,.12); color: #ff8f8f; font-size: 13px; }

@media (max-width: 640px) {
  .table-toolbar { align-items: stretch; flex-direction: column; }
  .search-input { width: 100%; }
  .table-wrap { overflow-x: auto; }
}
</style>
