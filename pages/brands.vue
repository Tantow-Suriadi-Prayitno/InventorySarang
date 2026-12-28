<template>
  <RoleGate :allowed="canManageProducts()">
    <div class="animate-slide-up">
      <div class="toolbar">
        <div>
          <h2 class="section-title">Manajemen Brand</h2>
          <p class="muted">Master brand untuk mengelompokkan katalog produk dan SKU.</p>
        </div>
        <button class="btn btn-primary" @click="openCreate">Tambah Brand</button>
      </div>
      <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>
      <div class="card" style="padding:0; overflow:hidden">
        <div class="table-wrap">
          <table>
            <thead><tr><th>Nama Brand</th><th>Jumlah Produk</th><th>Terdaftar</th><th>Aksi</th></tr></thead>
            <tbody>
              <tr v-if="loading"><td colspan="4" class="empty-cell">Memuat brand...</td></tr>
              <tr v-else-if="brands.length === 0"><td colspan="4" class="empty-cell">Belum ada brand.</td></tr>
              <tr v-for="brand in brands" :key="brand.id">
                <td class="brand-name">{{ brand.name }}</td>
                <td>{{ productCounts[brand.id] || 0 }}</td>
                <td class="muted">{{ formatDate(brand.created_at) }}</td>
                <td><div class="actions"><button class="btn btn-ghost btn-sm" @click="openEdit(brand)">Edit</button><button class="btn btn-danger btn-sm" @click="removeBrand(brand)">Hapus</button></div></td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
      <Teleport to="body">
        <div v-if="formOpen" class="modal-overlay" @click.self="formOpen = false">
          <div class="modal-box">
            <h2 class="modal-title">{{ editingId ? 'Edit Brand' : 'Tambah Brand' }}</h2>
            <form @submit.prevent="saveBrand">
              <div class="form-group"><label class="form-label">Nama Brand *</label><input v-model="name" class="input" required maxlength="100" placeholder="Contoh: Brand Vape" /></div>
              <div v-if="formError" class="form-error">{{ formError }}</div>
              <div class="form-actions"><button type="button" class="btn btn-ghost" @click="formOpen = false">Batal</button><button class="btn btn-primary" :disabled="saving">{{ saving ? 'Menyimpan...' : 'Simpan' }}</button></div>
            </form>
          </div>
        </div>
      </Teleport>
    </div>
  </RoleGate>
</template>

<script setup lang="ts">
import type { Brand, Product } from '~/composables/useInventory'

const { getBrands, createBrand, updateBrand, deleteBrand, getProducts, formatDate } = useInventory()
const { canManageProducts } = usePermissionSystem()
const brands = ref<Brand[]>([])
const products = ref<Product[]>([])
const loading = ref(true)
const saving = ref(false)
const formOpen = ref(false)
const editingId = ref<string | null>(null)
const name = ref('')
const formError = ref('')
const pageError = ref('')
const productCounts = computed(() => products.value.reduce<Record<string, number>>((counts, product) => {
  if (product.brand_id) counts[product.brand_id] = (counts[product.brand_id] || 0) + 1
  return counts
}, {}))

function openCreate() { editingId.value = null; name.value = ''; formError.value = ''; formOpen.value = true }
function openEdit(brand: Brand) { editingId.value = brand.id; name.value = brand.name; formError.value = ''; formOpen.value = true }

async function saveBrand() {
  const cleanName = name.value.trim()
  if (!cleanName) return
  if (brands.value.some(brand => brand.id !== editingId.value && brand.name.toLowerCase() === cleanName.toLowerCase())) {
    formError.value = 'Nama brand sudah digunakan.'
    return
  }
  saving.value = true
  formError.value = ''
  try {
    const saved = editingId.value ? await updateBrand(editingId.value, cleanName) : await createBrand(cleanName)
    const index = brands.value.findIndex(brand => brand.id === saved.id)
    if (index < 0) brands.value.push(saved)
    else brands.value[index] = saved
    brands.value.sort((a, b) => a.name.localeCompare(b.name))
    formOpen.value = false
  } catch (error: any) {
    formError.value = error?.message || 'Brand gagal disimpan.'
  } finally { saving.value = false }
}

async function removeBrand(brand: Brand) {
  if (!window.confirm(`Hapus brand "${brand.name}"? Produk terkait akan tetap ada tanpa brand.`)) return
  pageError.value = ''
  try {
    await deleteBrand(brand.id)
    brands.value = brands.value.filter(item => item.id !== brand.id)
    products.value = products.value.map(product => product.brand_id === brand.id ? { ...product, brand_id: null } : product)
  } catch (error: any) {
    pageError.value = error?.message || 'Brand gagal dihapus.'
  }
}

async function loadData() {
  loading.value = true
  pageError.value = ''
  try {
    const [brandRows, productRows] = await Promise.all([getBrands(), getProducts()])
    brands.value = brandRows
    products.value = productRows
  } catch (error: any) {
    pageError.value = error?.message || 'Data brand gagal dimuat.'
  } finally { loading.value = false }
}

onMounted(loadData)
</script>

<style scoped>
.toolbar { display:flex; align-items:center; justify-content:space-between; gap:16px; margin-bottom:20px; flex-wrap:wrap; }
.section-title { margin:0 0 6px; color:var(--text-primary); font-family:var(--font-display); font-size:14px; letter-spacing:.08em; text-transform:uppercase; }
.muted, .empty-cell { color:var(--text-muted); font-size:12px; }
.empty-cell { padding:46px; text-align:center; }
.brand-name { color:var(--text-primary); font-weight:600; }
.actions, .form-actions { display:flex; align-items:center; justify-content:flex-end; gap:8px; }
.form-actions { margin-top:22px; }
.form-error { margin-top:10px; color:var(--neon-red); font-size:12px; }
</style>
