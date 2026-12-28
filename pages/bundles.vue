<template>
  <RoleGate :allowed="canManageProducts()">
    <div class="animate-slide-up">
      <div class="toolbar">
        <div><h2 class="section-title">Bundling Produk</h2><p class="muted">Harga bundling dihitung dari total harga modal produk ditambah margin.</p></div>
        <button class="btn btn-primary" @click="openCreate">Buat Bundling</button>
      </div>
      <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>
      <div class="bundle-grid">
        <div v-if="loading" class="card bundle-empty muted">Memuat bundling...</div>
        <div v-else-if="bundles.length === 0" class="card bundle-empty muted">Belum ada bundling produk.</div>
        <article v-for="bundle in bundles" :key="bundle.id" class="card bundle-card">
          <div class="bundle-heading">
            <div><h3>{{ bundle.name }}</h3><span class="sku-chip">{{ bundle.sku }}</span></div>
            <span :class="bundle.is_active ? 'badge badge-green' : 'badge badge-red'">{{ bundle.is_active ? 'Aktif' : 'Nonaktif' }}</span>
          </div>
          <p v-if="bundle.description" class="muted">{{ bundle.description }}</p>
          <div class="bundle-items">
            <div v-for="item in bundle.bundle_items || []" :key="item.id" class="bundle-item">
              <span>{{ item.products?.name }} <small>({{ item.products?.sku }})</small></span><strong>× {{ item.quantity }}</strong>
            </div>
          </div>
          <div class="bundle-prices">
            <span>Modal {{ formatCurrency(bundle.cost_total) }}</span>
            <span>Margin {{ bundle.margin_type === 'percent' ? `${bundle.margin_value}%` : formatCurrency(bundle.margin_value) }}</span>
            <strong>Harga jual {{ formatCurrency(bundle.sale_price) }}</strong>
            <span>{{ bundle.store_visible ? 'Siap ekspor katalog' : 'Tidak ditampilkan di katalog' }}</span>
          </div>
          <div class="bundle-actions"><button class="btn btn-ghost btn-sm" @click="openEdit(bundle)">Edit</button><button class="btn btn-danger btn-sm" @click="removeBundle(bundle)">Hapus</button></div>
        </article>
      </div>
      <Teleport to="body">
        <div v-if="formOpen" class="modal-overlay" @click.self="formOpen = false">
          <div class="modal-box bundle-modal">
            <h2 class="modal-title">{{ editingId ? 'Edit Bundling' : 'Buat Bundling' }}</h2>
            <form @submit.prevent="saveBundle">
              <div class="form-grid">
                <div class="form-group"><label class="form-label">Nama Bundling *</label><input v-model="form.name" class="input" required maxlength="120" /></div>
                <div class="form-group"><label class="form-label">SKU Bundling *</label><input v-model="form.sku" class="input" required maxlength="80" /></div>
                <div class="form-group"><label class="form-label">Deskripsi</label><input v-model="form.description" class="input" maxlength="300" /></div>
              </div>
              <div class="items-heading"><h3>Komposisi produk</h3><button type="button" class="btn btn-ghost btn-sm" @click="addItem">+ Produk</button></div>
              <div v-for="(item, index) in form.items" :key="index" class="bundle-line">
                <select v-model="item.product_id" class="input" required>
                  <option value="">Pilih produk</option>
                  <option v-for="product in products" :key="product.id" :value="product.id" :disabled="form.items.some((other, itemIndex) => itemIndex !== index && other.product_id === product.id)">
                    {{ product.name }} · {{ product.sku }} · Modal {{ formatCurrency(product.cost_price) }}
                  </option>
                </select>
                <input v-model.number="item.quantity" class="input quantity-input" type="number" min="1" step="1" required aria-label="Jumlah produk" />
                <button v-if="form.items.length > 1" type="button" class="btn btn-danger btn-sm" @click="removeItem(index)">Hapus</button>
              </div>
              <div class="form-grid margin-grid">
                <div class="form-group"><label class="form-label">Jenis Margin</label><select v-model="form.margin_type" class="input"><option value="percent">Persentase (%)</option><option value="nominal">Nominal (Rp)</option></select></div>
                <div class="form-group"><label class="form-label">{{ form.margin_type === 'percent' ? 'Margin (%)' : 'Margin (Rp)' }}</label><input v-model.number="form.margin_value" class="input" type="number" min="0" step="0.01" required /></div>
                <div class="checkboxes">
                  <label class="active-toggle"><input v-model="form.is_active" type="checkbox" /> Bundling aktif</label>
                  <label class="active-toggle"><input v-model="form.store_visible" type="checkbox" /> Siap ekspor ke toko</label>
                </div>
              </div>
              <div class="price-preview"><span>Total harga modal</span><strong>{{ formatCurrency(totalCost) }}</strong><span>Harga jual bundling</span><strong class="sale-price">{{ formatCurrency(salePrice) }}</strong></div>
              <div v-if="formError" class="form-error" role="alert">{{ formError }}</div>
              <div class="form-actions"><button type="button" class="btn btn-ghost" @click="formOpen = false">Batal</button><button class="btn btn-primary" :disabled="saving">{{ saving ? 'Menyimpan...' : 'Simpan Bundling' }}</button></div>
            </form>
          </div>
        </div>
      </Teleport>
    </div>
  </RoleGate>
</template>

<script setup lang="ts">
import type { Bundle, Product } from '~/composables/useInventory'

const { getBundles, getProducts, saveBundle: saveBundleRecord, deleteBundle: deleteBundleRecord, formatCurrency } = useInventory()
const { canManageProducts } = usePermissionSystem()
const bundles = ref<Bundle[]>([])
const products = ref<Product[]>([])
const loading = ref(true)
const saving = ref(false)
const formOpen = ref(false)
const editingId = ref<string | null>(null)
const pageError = ref('')
const formError = ref('')
const form = reactive({
  name: '', sku: '', description: '', margin_type: 'percent' as 'percent' | 'nominal',
  margin_value: 0, is_active: true, store_visible: false, items: [{ product_id: '', quantity: 1 }],
})

const totalCost = computed(() => form.items.reduce((sum, item) => {
  const product = products.value.find(row => row.id === item.product_id)
  return sum + Number(product?.cost_price || 0) * Number(item.quantity || 0)
}, 0))
const salePrice = computed(() => totalCost.value + (form.margin_type === 'percent'
  ? Math.round(totalCost.value * Number(form.margin_value || 0)) / 100
  : Number(form.margin_value || 0)))

function resetForm() {
  form.name = ''
  form.sku = ''
  form.description = ''
  form.margin_type = 'percent'
  form.margin_value = 0
  form.is_active = true
  form.store_visible = false
  form.items = [{ product_id: '', quantity: 1 }]
}

function openCreate() {
  editingId.value = null
  resetForm()
  formError.value = ''
  formOpen.value = true
}

function openEdit(bundle: Bundle) {
  editingId.value = bundle.id
  form.name = bundle.name
  form.sku = bundle.sku
  form.description = bundle.description
  form.margin_type = bundle.margin_type
  form.margin_value = Number(bundle.margin_value)
  form.is_active = bundle.is_active
  form.store_visible = bundle.store_visible
  form.items = (bundle.bundle_items || []).map(item => ({ product_id: item.product_id, quantity: item.quantity }))
  formError.value = ''
  formOpen.value = true
}

function addItem() { form.items.push({ product_id: '', quantity: 1 }) }
function removeItem(index: number) { if (form.items.length > 1) form.items.splice(index, 1) }

async function saveBundle() {
  formError.value = ''
  if (!form.items.length || form.items.some(item => !item.product_id || !Number.isInteger(item.quantity) || item.quantity < 1)) {
    formError.value = 'Pilih produk dan jumlah yang valid untuk setiap baris.'
    return
  }
  if (new Set(form.items.map(item => item.product_id)).size !== form.items.length) {
    formError.value = 'Produk yang sama tidak boleh ditambahkan dua kali.'
    return
  }
  saving.value = true
  try {
    await saveBundleRecord({
      id: editingId.value || undefined,
      name: form.name.trim(),
      sku: form.sku.trim(),
      description: form.description.trim(),
      margin_type: form.margin_type,
      margin_value: form.margin_value,
      is_active: form.is_active,
      store_visible: form.store_visible,
      items: form.items.map(item => ({ ...item })),
    })
    formOpen.value = false
    await loadData()
  } catch (error: any) {
    formError.value = error?.message || 'Bundling gagal disimpan.'
  } finally { saving.value = false }
}

async function removeBundle(bundle: Bundle) {
  if (!window.confirm(`Hapus bundling "${bundle.name}"?`)) return
  pageError.value = ''
  try {
    await deleteBundleRecord(bundle.id)
    bundles.value = bundles.value.filter(item => item.id !== bundle.id)
  } catch (error: any) {
    pageError.value = error?.message || 'Bundling gagal dihapus.'
  }
}

async function loadData() {
  loading.value = true
  pageError.value = ''
  try {
    const [bundleRows, productRows] = await Promise.all([getBundles(), getProducts({ active_only: true })])
    bundles.value = bundleRows
    products.value = productRows
  } catch (error: any) {
    pageError.value = error?.message || 'Data bundling gagal dimuat.'
  } finally { loading.value = false }
}

onMounted(loadData)
</script>

<style scoped>
.toolbar { display:flex; align-items:flex-start; justify-content:space-between; gap:16px; margin-bottom:20px; flex-wrap:wrap; }
.section-title { margin:0 0 6px; color:var(--text-primary); font-family:var(--font-display); font-size:14px; letter-spacing:.08em; text-transform:uppercase; }
.muted { color:var(--text-muted); font-size:12px; }
.bundle-grid { display:grid; grid-template-columns:repeat(auto-fit, minmax(min(100%, 300px), 1fr)); gap:14px; }
.bundle-empty { grid-column:1 / -1; min-height:110px; display:flex; align-items:center; padding:32px; }
.bundle-card { display:flex; flex-direction:column; gap:12px; }
.bundle-heading, .bundle-prices > span, .bundle-prices > strong { display:flex; justify-content:space-between; align-items:center; gap:10px; }
.bundle-heading h3 { margin:0 0 6px; color:var(--text-primary); font-size:14px; }
.sku-chip { padding:3px 8px; border:1px solid var(--border-color); border-radius:4px; color:var(--text-muted); font-size:10px; }
.badge { padding:4px 8px; border:1px solid currentColor; border-radius:99px; font-size:10px; }
.badge-green { color:var(--neon-green); }.badge-red { color:var(--neon-red); }
.bundle-items { display:grid; gap:7px; padding:10px 0; border-top:1px solid var(--border-color); border-bottom:1px solid var(--border-color); }
.bundle-item { display:flex; justify-content:space-between; gap:10px; color:var(--text-secondary); font-size:11px; }
.bundle-item small { color:var(--text-muted); }
.bundle-prices { display:grid; gap:6px; color:var(--text-muted); font-size:11px; }
.bundle-prices strong { color:var(--text-primary); font-size:13px; }
.bundle-prices .sale-price { color:var(--neon-green); }
.bundle-actions { display:flex; justify-content:flex-end; gap:8px; margin-top:auto; }
.bundle-modal { max-width:720px; }
.form-grid { display:grid; grid-template-columns:repeat(2, minmax(0, 1fr)); gap:12px; }
.form-group { display:flex; flex-direction:column; gap:6px; }
.form-label { color:var(--text-secondary); font-size:11px; }
.items-heading { display:flex; justify-content:space-between; align-items:center; margin:18px 0 10px; }
.items-heading h3 { margin:0; color:var(--text-primary); font-size:12px; }
.bundle-line { display:grid; grid-template-columns:1fr 90px auto; gap:8px; margin-bottom:8px; }
.margin-grid { align-items:end; margin-top:16px; }
.checkboxes { display:flex; flex-direction:column; gap:7px; }
.active-toggle { display:flex; align-items:center; gap:8px; padding-bottom:10px; color:var(--text-secondary); font-size:11px; }
.price-preview { display:grid; grid-template-columns:1fr auto; gap:8px; padding:12px; margin-top:16px; border:1px solid var(--border-color); border-radius:var(--radius-sm); color:var(--text-secondary); font-size:12px; }
.sale-price { color:var(--neon-green); }
.form-actions { display:flex; justify-content:space-between; margin-top:20px; }
.form-error { padding:10px 12px; margin-top:12px; border:1px solid rgba(255,95,95,.35); border-radius:8px; color:#ff8f8f; font-size:12px; }
@media (max-width:560px) { .form-grid { grid-template-columns:1fr; }.bundle-line { grid-template-columns:1fr 70px; }.bundle-line .btn { grid-column:1 / -1; justify-self:start; } }
</style>
