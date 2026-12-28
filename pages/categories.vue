<template>
  <RoleGate :allowed="canManageCategories()">
    <div class="animate-slide-up">
      <div class="toolbar">
        <div>
          <h2 class="section-title">Manajemen Kategori</h2>
          <p class="muted">Buat, ubah, dan hapus kategori produk.</p>
        </div>
        <button class="btn btn-primary" @click="openCreate">Tambah Kategori</button>
      </div>

      <div class="card" style="padding: 0; overflow: hidden;">
        <div class="table-wrap">
          <table>
            <thead><tr><th>Nama</th><th>Warna</th><th>Jumlah Produk</th><th>Aksi</th></tr></thead>
            <tbody>
              <tr v-if="loading"><td colspan="4" class="empty-cell">Memuat kategori...</td></tr>
              <tr v-else-if="categories.length === 0"><td colspan="4" class="empty-cell">Belum ada kategori.</td></tr>
              <tr v-for="category in categories" :key="category.id">
                <td><span class="badge" :style="{ color: category.color, borderColor: `${category.color}80`, background: `${category.color}15` }">{{ category.name }}</span></td>
                <td><span class="color-dot" :style="{ background: category.color }"></span>{{ category.color }}</td>
                <td>{{ productCounts[category.id] || 0 }}</td>
                <td><div class="action-btns"><button class="btn btn-ghost btn-sm" @click="openEdit(category)">Edit</button><button class="btn btn-danger btn-sm" @click="removeCategory(category)">Hapus</button></div></td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>

      <Teleport to="body">
        <div v-if="formOpen" class="modal-overlay" @click.self="formOpen = false">
          <div class="modal-box">
            <h2 class="modal-title">{{ editingId ? 'Edit Kategori' : 'Tambah Kategori' }}</h2>
            <form @submit.prevent="saveCategory">
              <div class="form-group"><label class="form-label">Nama Kategori *</label><input v-model="form.name" class="input" required maxlength="80" /></div>
              <div class="form-group" style="margin-top: 16px;"><label class="form-label">Warna</label><input v-model="form.color" class="input color-picker" type="color" /></div>
              <div v-if="errorMessage" class="form-error">{{ errorMessage }}</div>
              <div class="flex justify-between" style="margin-top: 24px;"><button type="button" class="btn btn-ghost" @click="formOpen = false">Batal</button><button class="btn btn-primary" :disabled="saving">{{ saving ? 'Menyimpan...' : 'Simpan' }}</button></div>
            </form>
          </div>
        </div>
      </Teleport>
    </div>
  </RoleGate>
</template>

<script setup lang="ts">
import type { Category } from '~/composables/useInventory'

const { getCategories, getProducts, createCategory, updateCategory, deleteCategory } = useInventory()
const { canManageCategories } = usePermissionSystem()
const categories = ref<Category[]>([])
const productCounts = ref<Record<string, number>>({})
const loading = ref(true)
const saving = ref(false)
const formOpen = ref(false)
const editingId = ref<string | null>(null)
const errorMessage = ref('')
const form = ref({ name: '', color: '#00ff88' })

function openCreate() { editingId.value = null; form.value = { name: '', color: '#00ff88' }; errorMessage.value = ''; formOpen.value = true }
function openEdit(category: Category) { editingId.value = category.id; form.value = { name: category.name, color: category.color }; errorMessage.value = ''; formOpen.value = true }

async function saveCategory() {
  const name = form.value.name.trim()
  if (!name) return
  if (categories.value.some(category => category.id !== editingId.value && category.name.toLowerCase() === name.toLowerCase())) { errorMessage.value = 'Nama kategori sudah digunakan.'; return }
  saving.value = true
  try {
    const saved = editingId.value ? await updateCategory(editingId.value, { name, color: form.value.color }) : await createCategory({ name, color: form.value.color })
    const index = categories.value.findIndex(category => category.id === saved.id)
    if (index === -1) categories.value.push(saved)
    else categories.value[index] = saved
    categories.value.sort((a, b) => a.name.localeCompare(b.name))
    formOpen.value = false
  } catch (error: any) { errorMessage.value = error?.message || 'Kategori gagal disimpan.' }
  finally { saving.value = false }
}

async function removeCategory(category: Category) {
  if (!window.confirm(`Hapus kategori "${category.name}"? Produk akan menjadi tanpa kategori.`)) return
  try { await deleteCategory(category.id); categories.value = categories.value.filter(item => item.id !== category.id) }
  catch (error: any) { window.alert(error?.message || 'Kategori gagal dihapus.') }
}

async function loadData() {
  loading.value = true
  try {
    const [categoryRows, products] = await Promise.all([getCategories(), getProducts()])
    categories.value = categoryRows
    productCounts.value = products.reduce<Record<string, number>>((counts, product) => { if (product.category_id) counts[product.category_id] = (counts[product.category_id] || 0) + 1; return counts }, {})
  } finally { loading.value = false }
}

onMounted(() => { if (canManageCategories()) loadData() })
</script>

<style scoped>
.toolbar { display: flex; align-items: center; justify-content: space-between; gap: 16px; margin-bottom: 20px; flex-wrap: wrap; }
.section-title { font-family: var(--font-display); font-size: 14px; font-weight: 700; text-transform: uppercase; letter-spacing: .08em; color: var(--text-primary); margin-bottom: 6px; }
.muted, .empty-cell { color: var(--text-muted); font-size: 12px; }
.empty-cell { text-align: center; padding: 48px; }
.color-dot { display: inline-block; width: 14px; height: 14px; border-radius: 50%; margin-right: 8px; vertical-align: -2px; }
.color-picker { height: 44px; padding: 4px; }
.form-error { margin-top: 12px; color: var(--neon-red); font-size: 12px; }
</style>