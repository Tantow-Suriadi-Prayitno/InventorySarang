.<template>
  <RoleGate :allowed="canViewProducts()">
    <div class="animate-slide-up">
      <div class="toolbar">
        <div><h2 class="section-title">SKU &amp; Katalog Online</h2><p class="muted">SKU adalah kode unik tiap produk/varian. Produk dan bundling yang ditandai siap toko dapat diekspor.</p></div>
        <button class="btn btn-primary" :disabled="exporting || (!storeProducts.length && !storeBundles.length)" @click="exportCatalog">{{ exporting ? 'Mengekspor...' : 'Ekspor Katalog JSON' }}</button>
      </div>
      <div class="filters">
        <input v-model="search" class="input search-input" type="search" placeholder="Cari nama atau SKU..." />
        <select v-model="brandFilter" class="input"><option value="">Semua brand</option><option v-for="brand in brands" :key="brand.id" :value="brand.id">{{ brand.name }}</option></select>
        <select v-model="categoryFilter" class="input"><option value="">Semua kategori</option><option v-for="category in categories" :key="category.id" :value="category.id">{{ category.name }}</option></select>
        <label class="online-filter"><input v-model="onlineOnly" type="checkbox" /> Siap toko saja</label>
      </div>
      <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>
      <div class="card" style="padding:0; overflow:hidden">
        <div class="table-wrap">
          <table>
            <thead><tr><th>SKU</th><th>Produk / Varian</th><th>Brand</th><th>Kategori</th><th>Stok</th><th>Harga Jual</th><th>Toko Online</th></tr></thead>
            <tbody>
              <tr v-if="loading"><td colspan="7" class="empty-cell">Memuat SKU...</td></tr>
              <tr v-else-if="filteredProducts.length === 0"><td colspan="7" class="empty-cell">SKU tidak ditemukan.</td></tr>
              <tr v-for="product in filteredProducts" :key="product.id">
                <td><span class="sku-chip">{{ product.sku }}</span></td>
                <td class="product-cell"><strong>{{ product.name }}</strong><span v-if="product.variant_name" class="muted">{{ product.variant_name }}</span></td>
                <td>{{ product.brands?.name || product.brand || '—' }}</td>
                <td>{{ product.categories?.name || '—' }}</td>
                <td>{{ product.stock }} {{ product.unit }}</td>
                <td class="price">{{ formatCurrency(product.price) }}</td>
                <td>
                  <label class="online-toggle">
                    <input type="checkbox" :checked="product.store_visible" :disabled="!canManageProducts() || savingId === product.id" @change="toggleStoreVisibility(product)" />
                    <span>{{ product.store_visible ? 'Siap ekspor' : 'Tidak ditampilkan' }}</span>
                  </label>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
      <p class="integration-note">Ekspor JSON adalah format pertukaran katalog umum, belum sinkron langsung ke toko. Integrasi otomatis memerlukan platform toko dan kredensial API.</p>
    </div>
  </RoleGate>
</template>

<script setup lang="ts">
import type { Bundle, Category, Product } from '~/composables/useInventory'

const { getProducts, getBrands, getCategories, getBundles, updateProduct, formatCurrency } = useInventory()
const { canManageProducts, canViewProducts } = usePermissionSystem()
const products = ref<Product[]>([])
const bundles = ref<Bundle[]>([])
const brands = ref<Awaited<ReturnType<typeof getBrands>>>([])
const categories = ref<Category[]>([])
const search = ref('')
const brandFilter = ref('')
const categoryFilter = ref('')
const onlineOnly = ref(false)
const loading = ref(true)
const exporting = ref(false)
const savingId = ref('')
const pageError = ref('')

const filteredProducts = computed(() => {
  const term = search.value.trim().toLocaleLowerCase()
  return products.value.filter(product => {
    const matchesText = !term || product.name.toLocaleLowerCase().includes(term) || product.sku.toLocaleLowerCase().includes(term)
    const matchesBrand = !brandFilter.value || product.brand_id === brandFilter.value
    const matchesCategory = !categoryFilter.value || product.category_id === categoryFilter.value
    return matchesText && matchesBrand && matchesCategory && (!onlineOnly.value || product.store_visible)
  })
})
const storeProducts = computed(() => products.value.filter(product => product.is_active && product.store_visible))
const storeBundles = computed(() => bundles.value.filter(bundle => bundle.is_active && bundle.store_visible))

async function toggleStoreVisibility(product: Product) {
  savingId.value = product.id
  pageError.value = ''
  try {
    const updated = await updateProduct(product.id, { store_visible: !product.store_visible })
    const index = products.value.findIndex(item => item.id === product.id)
    if (index >= 0) products.value[index] = updated
  } catch (error: any) {
    pageError.value = error?.message || 'Status toko online gagal diperbarui.'
  } finally { savingId.value = '' }
}

async function exportCatalog() {
  exporting.value = true
  pageError.value = ''
  try {
    const payload = {
      format: 'inventory-catalog-v1',
      exported_at: new Date().toISOString(),
      products: storeProducts.value.map(product => ({
        sku: product.sku,
        name: product.name,
        description: product.description,
        brand: product.brands?.name || product.brand || '',
        category: product.categories?.name || '',
        variant: { name: product.variant_name || '', attributes: product.variant_attributes || {} },
        price: product.price,
        stock: product.stock,
        unit: product.unit,
      })),
      bundles: storeBundles.value.map(bundle => ({
        sku: bundle.sku,
        name: bundle.name,
        description: bundle.description,
        price: bundle.sale_price,
        cost: bundle.cost_total,
        stock: (bundle.bundle_items || []).reduce((available, item) => Math.min(
          available,
          Math.floor(Number(item.products?.stock || 0) / item.quantity),
        ), bundle.bundle_items?.length ? Number.POSITIVE_INFINITY : 0),
        items: (bundle.bundle_items || []).map(item => ({
          sku: item.products?.sku,
          name: item.products?.name,
          quantity: item.quantity,
        })),
      })),
    }
    const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' })
    const url = URL.createObjectURL(blob)
    const anchor = document.createElement('a')
    anchor.href = url
    anchor.download = `catalog-${new Date().toISOString().slice(0, 10)}.json`
    anchor.click()
    window.setTimeout(() => URL.revokeObjectURL(url), 1000)
  } catch (error: any) {
    pageError.value = error?.message || 'Katalog gagal diekspor.'
  } finally { exporting.value = false }
}

async function loadData() {
  loading.value = true
  pageError.value = ''
  try {
    const [productRows, brandRows, categoryRows, bundleRows] = await Promise.all([getProducts(), getBrands(), getCategories(), getBundles()])
    products.value = productRows
    brands.value = brandRows
    categories.value = categoryRows
    bundles.value = bundleRows
  } catch (error: any) {
    pageError.value = error?.message || 'Data SKU gagal dimuat.'
  } finally { loading.value = false }
}

onMounted(loadData)
</script>

<style scoped>
.toolbar { display:flex; align-items:flex-start; justify-content:space-between; gap:16px; margin-bottom:16px; flex-wrap:wrap; }
.section-title { margin:0 0 6px; color:var(--text-primary); font-family:var(--font-display); font-size:14px; letter-spacing:.08em; text-transform:uppercase; }
.muted { color:var(--text-muted); font-size:11px; }
.filters { display:flex; align-items:center; gap:10px; margin-bottom:16px; flex-wrap:wrap; }
.search-input { width:min(100%, 280px); }
.filters select { width:auto; min-width:155px; }
.online-filter, .online-toggle { display:flex; align-items:center; gap:7px; color:var(--text-secondary); font-size:11px; white-space:nowrap; }
.sku-chip { padding:3px 8px; border:1px solid var(--border-color); border-radius:4px; color:var(--text-muted); font-family:var(--font-display); font-size:11px; }
.product-cell { display:flex; flex-direction:column; gap:3px; color:var(--text-primary); }
.price { color:var(--neon-cyan); text-align:right; white-space:nowrap; }
.empty-cell { padding:44px; color:var(--text-muted); text-align:center; }
.form-error { padding:10px 12px; margin-bottom:14px; border:1px solid rgba(255,95,95,.35); border-radius:8px; color:#ff8f8f; font-size:13px; }
.integration-note { margin:12px 0 0; color:var(--text-muted); font-size:11px; }
</style>
