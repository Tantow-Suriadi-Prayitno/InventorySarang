<template>
  <RoleGate :allowed="canManageProducts()">
    <div class="animate-slide-up">
      <div class="toolbar">
        <div><h2 class="section-title">Varian Produk</h2><p class="muted">Setiap varian tetap memakai SKU dan stoknya sendiri.</p></div>
        <input v-model="search" class="input search-input" type="search" placeholder="Cari produk, varian, atau SKU..." />
      </div>
      <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>
      <div class="card" style="padding:0; overflow:hidden">
        <div class="table-wrap">
          <table>
            <thead><tr><th>Produk</th><th>SKU</th><th>Brand</th><th>Varian</th><th>Atribut</th><th>Stok</th><th>Aksi</th></tr></thead>
            <tbody>
              <tr v-if="loading"><td colspan="7" class="empty-cell">Memuat produk...</td></tr>
              <tr v-else-if="filteredProducts.length === 0"><td colspan="7" class="empty-cell">Produk tidak ditemukan.</td></tr>
              <tr v-for="product in filteredProducts" :key="product.id">
                <td class="product-name">{{ product.name }}</td>
                <td><span class="sku-chip">{{ product.sku }}</span></td>
                <td>{{ product.brands?.name || product.brand || '—' }}</td>
                <td>{{ product.variant_name || '—' }}</td>
                <td class="muted">{{ formatAttributes(product.variant_attributes) || '—' }}</td>
                <td>{{ product.stock }} {{ product.unit }}</td>
                <td><button class="btn btn-ghost btn-sm" @click="openEdit(product)">Atur Varian</button></td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
      <Teleport to="body">
        <div v-if="editingProduct" class="modal-overlay" @click.self="editingProduct = null">
          <div class="modal-box">
            <h2 class="modal-title">Atur Varian Produk</h2>
            <p class="muted">{{ editingProduct.name }} · SKU {{ editingProduct.sku }}</p>
            <form @submit.prevent="saveVariant">
              <div class="form-group" style="margin-top:16px"><label class="form-label">Nama Varian</label><input v-model="form.variant_name" class="input" placeholder="Contoh: Hitam / 2ml" maxlength="120" /></div>
              <div class="form-group" style="margin-top:16px"><label class="form-label">Atribut (format: nama=nilai, pisahkan dengan koma)</label><input v-model="form.attributes" class="input" placeholder="Warna=Hitam, Kapasitas=2ml" /><span class="muted">Contoh: Warna=Hitam, Kapasitas=2ml</span></div>
              <div v-if="formError" class="form-error">{{ formError }}</div>
              <div class="form-actions"><button type="button" class="btn btn-ghost" @click="editingProduct = null">Batal</button><button class="btn btn-primary" :disabled="saving">{{ saving ? 'Menyimpan...' : 'Simpan Varian' }}</button></div>
            </form>
          </div>
        </div>
      </Teleport>
    </div>
  </RoleGate>
</template>

<script setup lang="ts">
import type { Product } from '~/composables/useInventory'

const { getProducts, updateProduct } = useInventory()
const { canManageProducts } = usePermissionSystem()
const products = ref<Product[]>([])
const search = ref('')
const loading = ref(true)
const saving = ref(false)
const pageError = ref('')
const formError = ref('')
const editingProduct = ref<Product | null>(null)
const form = reactive({ variant_name: '', attributes: '' })
const filteredProducts = computed(() => {
  const term = search.value.trim().toLocaleLowerCase()
  if (!term) return products.value
  return products.value.filter(product =>
    [product.name, product.sku, product.brands?.name || product.brand, product.variant_name || '']
      .some(value => value.toLocaleLowerCase().includes(term)),
  )
})

function formatAttributes(attributes?: Record<string, string>) {
  return Object.entries(attributes || {}).map(([key, value]) => `${key}: ${value}`).join(', ')
}

function openEdit(product: Product) {
  editingProduct.value = product
  form.variant_name = product.variant_name || ''
  form.attributes = Object.entries(product.variant_attributes || {}).map(([key, value]) => `${key}=${value}`).join(', ')
  formError.value = ''
}

function parseAttributes(value: string) {
  const result: Record<string, string> = {}
  for (const pair of value.split(',')) {
    const [key, ...rest] = pair.split('=')
    if (!key?.trim() && !rest.length) continue
    if (!key?.trim() || !rest.join('=').trim()) throw new Error('Atribut harus memakai format nama=nilai.')
    result[key.trim()] = rest.join('=').trim()
  }
  return result
}

async function saveVariant() {
  if (!editingProduct.value) return
  saving.value = true
  formError.value = ''
  try {
    const attributes = parseAttributes(form.attributes)
    const updated = await updateProduct(editingProduct.value.id, {
      variant_name: form.variant_name.trim(),
      variant_attributes: attributes,
    })
    const index = products.value.findIndex(product => product.id === updated.id)
    if (index >= 0) products.value[index] = updated
    editingProduct.value = null
  } catch (error: any) {
    formError.value = error?.message || 'Varian gagal disimpan.'
  } finally { saving.value = false }
}

async function loadData() {
  loading.value = true
  pageError.value = ''
  try { products.value = await getProducts() }
  catch (error: any) { pageError.value = error?.message || 'Daftar produk gagal dimuat.' }
  finally { loading.value = false }
}

onMounted(loadData)
</script>

<style scoped>
.toolbar { display:flex; align-items:center; justify-content:space-between; gap:16px; margin-bottom:20px; flex-wrap:wrap; }
.section-title { margin:0 0 6px; color:var(--text-primary); font-family:var(--font-display); font-size:14px; letter-spacing:.08em; text-transform:uppercase; }
.muted, .empty-cell { color:var(--text-muted); font-size:12px; }
.empty-cell { padding:44px; text-align:center; }
.search-input { width:min(100%, 340px); }
.product-name { color:var(--text-primary); font-weight:600; }
.sku-chip { padding:3px 8px; border:1px solid var(--border-color); border-radius:4px; color:var(--text-muted); font-family:var(--font-display); font-size:11px; }
.form-actions { display:flex; justify-content:space-between; gap:8px; margin-top:22px; }
.form-error { margin-top:10px; color:var(--neon-red); font-size:12px; }
</style>
