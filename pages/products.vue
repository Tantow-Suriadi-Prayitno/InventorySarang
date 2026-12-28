<template>
  <div class="animate-slide-up">
    <!-- Toolbar -->
    <div class="toolbar">
      <div class="toolbar-left">
        <div class="search-wrap">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="search-icon">
            <circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/>
          </svg>
          <input v-model="search" type="text" class="input search-input" placeholder="Cari produk..." />
        </div>
        <select v-model="categoryFilter" class="input" style="width: 160px;">
          <option value="">Semua Kategori</option>
          <option v-for="cat in categories" :key="cat.id" :value="cat.id">{{ cat.name }}</option>
        </select>
        <select v-model="brandFilter" class="input" style="width: 160px;">
          <option value="">Semua Brand</option>
          <option v-for="brand in brands" :key="brand.id" :value="brand.id">{{ brand.name }}</option>
        </select>
        <button v-if="canManageProducts()" class="btn btn-ghost btn-sm" @click="showCategoryModal = true">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>
          </svg>
          Kategori
        </button>
      </div>
      <div class="toolbar-right">
        <div v-if="!canManageProducts()" class="muted" style="font-size: 12px;">Mode hanya lihat</div>
        <button v-if="canManageProducts()" class="btn btn-primary" @click="openAddModal">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>
          </svg>
          Tambah Produk
        </button>
      </div>
    </div>

    <div v-if="generatedQrProduct && generatedQrDataUrl" class="generated-qr-card">
      <div class="generated-qr-title">QR otomatis dibuat</div>
      <div class="generated-qr-body">
        <img :src="generatedQrDataUrl" alt="QR code produk" class="generated-qr-image" />
        <div class="generated-qr-info">
          <div class="generated-qr-name">{{ generatedQrProduct.name }}</div>
          <div class="generated-qr-meta">SKU: {{ generatedQrProduct.sku }}</div>
          <div class="generated-qr-meta">Stok: {{ generatedQrProduct.stock }} {{ generatedQrProduct.unit }}</div>
          <button class="btn btn-primary btn-sm" style="margin-top: 8px;" @click="printGeneratedQr">Cetak QR</button>
        </div>
      </div>
    </div>

    <!-- Products table -->
    <div class="card" style="padding: 0; overflow: hidden;">
      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>Produk</th>
              <th>SKU</th>
              <th>Kategori</th>
              <th>Brand</th>
              <th style="text-align: right;">Harga Jual</th>
              <th style="text-align: center;">Stok</th>
              <th style="text-align: center;">Status</th>
              <th style="text-align: center;">Aksi</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="loading">
              <td colspan="8" style="text-align: center; padding: 48px; color: var(--text-muted);">
                <div class="loading-dots">
                  <span></span><span></span><span></span>
                </div>
              </td>
            </tr>
            <tr v-else-if="filteredProducts.length === 0">
              <td colspan="8" style="text-align: center; padding: 48px; color: var(--text-muted);">
                Tidak ada produk ditemukan
              </td>
            </tr>
            <tr v-for="p in filteredProducts" :key="p.id">
              <td>
                <div class="product-name-cell">
                  <div class="product-avatar" :style="{ borderColor: getCategoryColor(p.category_id) }">
                    {{ p.name.charAt(0) }}
                  </div>
                  <div>
                    <div style="font-weight: 500; font-size: 13px;">{{ p.name }}</div>
                    <div style="font-size: 11px; color: var(--text-muted);">{{ p.description?.slice(0, 40) }}{{ p.description?.length > 40 ? '...' : '' }}</div>
                  </div>
                </div>
              </td>
              <td><span class="sku-chip">{{ p.sku }}</span></td>
              <td>
                <span v-if="p.categories" class="badge" :style="{ color: p.categories.color, borderColor: p.categories.color + '50', background: p.categories.color + '15' }">
                  {{ p.categories.name }}
                </span>
                <span v-else class="badge badge-cyan">—</span>
              </td>
              <td style="color: var(--text-secondary);">{{ p.brands?.name || p.brand || '—' }}</td>
              <td style="text-align: right; font-family: var(--font-display); font-size: 13px; color: var(--neon-cyan);">
                {{ formatCurrency(p.price) }}
              </td>
              <td style="text-align: center;">
                <div class="stock-cell">
                  <span class="stock-number" :class="getStockClass(p)">{{ p.stock }}</span>
                  <span style="font-size: 11px; color: var(--text-muted);">{{ p.unit }}</span>
                </div>
              </td>
              <td style="text-align: center;">
                <span :class="p.is_active ? 'badge badge-green' : 'badge badge-red'">
                  {{ p.is_active ? 'Aktif' : 'Nonaktif' }}
                </span>
              </td>
              <td style="text-align: center;">
                <div class="action-btns">
                  <button v-if="canManageProducts()" class="btn btn-ghost btn-icon" title="Edit" @click="openEditModal(p)">
                    <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                      <path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"/>
                      <path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"/>
                    </svg>
                  </button>
                  <button
                    v-if="canManageProducts()"
                    class="btn btn-icon"
                    :class="p.is_active ? 'btn-danger' : 'btn-success'"
                    :title="p.is_active ? 'Nonaktifkan' : 'Aktifkan'"
                    @click="toggleActive(p)"
                  >
                    <svg v-if="p.is_active" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                      <circle cx="12" cy="12" r="10"/><line x1="4.93" y1="4.93" x2="19.07" y2="19.07"/>
                    </svg>
                    <svg v-else width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                      <polyline points="20 6 9 17 4 12"/>
                    </svg>
                  </button>
                  <button
                    v-if="canManageProducts()"
                    class="btn btn-danger btn-icon"
                    title="Hapus produk"
                    :disabled="deletingId === p.id"
                    @click="removeProduct(p)"
                  >
                    <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                      <polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/><line x1="10" y1="11" x2="10" y2="17"/><line x1="14" y1="11" x2="14" y2="17"/>
                    </svg>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Product Modal -->
    <Teleport to="body">
      <div v-if="showModal" class="modal-overlay animate-fade" @click.self="closeModal">
        <div class="modal-box animate-slide-up">
          <h2 class="modal-title">{{ isEditing ? 'Edit Produk' : 'Tambah Produk Baru' }}</h2>

          <form @submit.prevent="saveProduct">
            <div class="grid-2" style="gap: 16px; margin-bottom: 16px;">
              <div class="form-group">
                <label class="form-label">Nama Produk *</label>
                <input v-model="form.name" type="text" class="input" required placeholder="Nama produk" />
              </div>
              <div class="form-group">
                <label class="form-label">SKU *</label>
                <input v-model="form.sku" type="text" class="input" required placeholder="POD-001" />
              </div>
            </div>

            <div class="grid-2" style="gap: 16px; margin-bottom: 16px;">
              <div class="form-group">
                <label class="form-label">Kategori</label>
                <select v-model="form.category_id" class="input">
                  <option value="">Pilih Kategori</option>
                  <option v-for="cat in categories" :key="cat.id" :value="cat.id">{{ cat.name }}</option>
                </select>
              </div>
              <div class="form-group">
                <label class="form-label">Brand</label>
                <select v-model="form.brand_id" class="input">
                  <option value="">Pilih Brand</option>
                  <option v-for="brand in brands" :key="brand.id" :value="brand.id">{{ brand.name }}</option>
                </select>
              </div>
            </div>

            <div class="grid-2" style="gap: 16px; margin-bottom: 16px;">
              <div class="form-group">
                <label class="form-label">Nama Varian</label>
                <input v-model="form.variant_name" type="text" class="input" placeholder="Contoh: Hitam / 2ml" />
              </div>
              <div class="form-group">
                <label class="form-label">Atribut Varian</label>
                <input v-model="form.variant_attributes_text" type="text" class="input" placeholder="Warna=Hitam, Kapasitas=2ml" />
              </div>
            </div>

            <div class="grid-2" style="gap: 16px; margin-bottom: 16px;">
              <div class="form-group">
                <label class="form-label">Harga Jual (Rp) *</label>
                <input v-model.number="form.price" type="number" class="input" required min="0" />
              </div>
              <div class="form-group">
                <label class="form-label">Harga Modal (Rp)</label>
                <input v-model.number="form.cost_price" type="number" class="input" min="0" />
              </div>
            </div>

            <div class="grid-2" style="gap: 16px; margin-bottom: 16px;">
              <div class="form-group">
                <label class="form-label">Stok Awal</label>
                <input v-model.number="form.stock" type="number" class="input" min="0" :disabled="isEditing" />
              </div>
              <div class="form-group">
                <label class="form-label">Stok Minimum</label>
                <input v-model.number="form.min_stock" type="number" class="input" min="0" />
              </div>
            </div>

            <div class="form-group" style="margin-bottom: 16px;">
              <label class="form-label">Satuan</label>
              <select v-model="form.unit" class="input">
                <option value="pcs">pcs</option>
                <option value="botol">botol</option>
                <option value="pack">pack</option>
                <option value="box">box</option>
                <option value="set">set</option>
              </select>
            </div>

            <div class="form-group" style="margin-bottom: 24px;">
              <label class="form-label">Deskripsi</label>
              <textarea v-model="form.description" class="input" placeholder="Deskripsi produk"></textarea>
            </div>

            <div v-if="registrationError" class="form-error">{{ registrationError }}</div>

            <div class="flex gap-3 justify-between">
              <button type="button" class="btn btn-ghost" @click="closeModal">Batal</button>
              <button type="submit" class="btn btn-primary" :disabled="saving">
                {{ saving ? 'Menyimpan...' : isEditing ? 'Simpan Perubahan' : 'Tambah Produk' }}
              </button>
            </div>
          </form>
        </div>
      </div>
    </Teleport>

    <!-- Category Modal -->
    <CategoryModal
      :show="showCategoryModal"
      :categories="categories"
      @close="showCategoryModal = false"
      @created="onCategoryCreated"
    />
  </div>
</template>

<script setup lang="ts">
import type { Brand, Category, Product } from '~/composables/useInventory'
import QRCode from 'qrcode'

const { getCategories, getBrands, getProducts, createProduct, updateProduct, deleteProduct, formatCurrency } = useInventory()
const { canManageProducts, canViewProducts } = usePermissionSystem()

const loading = ref(true)
const saving = ref(false)
const products = ref<Product[]>([])
const categories = ref<Awaited<ReturnType<typeof getCategories>>>([])
const brands = ref<Brand[]>([])
const search = ref('')
const categoryFilter = ref('')
const brandFilter = ref('')
const showModal = ref(false)
const showCategoryModal = ref(false)
const isEditing = ref(false)
const editingId = ref<string | null>(null)
const registrationError = ref('')
const generatedQrDataUrl = ref('')
const generatedQrProduct = ref<Product | null>(null)
const deletingId = ref<string | null>(null)

const defaultForm = () => ({
  name: '', sku: '', category_id: '', description: '', price: 0, cost_price: 0,
  stock: 0, min_stock: 5, unit: 'pcs', brand: '', brand_id: '', variant_name: '',
  variant_attributes_text: '', image_url: '', is_active: true,
})
const form = ref(defaultForm())

const filteredProducts = computed(() => {
  let list = products.value
  if (search.value) list = list.filter(p => p.name.toLowerCase().includes(search.value.toLowerCase()) || p.sku.toLowerCase().includes(search.value.toLowerCase()))
  if (categoryFilter.value) list = list.filter(p => p.category_id === categoryFilter.value)
  if (brandFilter.value) list = list.filter(p => p.brand_id === brandFilter.value)
  return list
})

function getCategoryColor(categoryId: string | null) {
  const cat = categories.value.find(c => c.id === categoryId)
  return cat?.color || '#4a6080'
}

function getStockClass(p: Product) {
  if (p.stock === 0) return 'stock-zero'
  if (p.stock <= p.min_stock) return 'stock-low'
  return 'stock-ok'
}

function openAddModal() {
  isEditing.value = false
  editingId.value = null
  registrationError.value = ''
  form.value = defaultForm()
  showModal.value = true
}

function openEditModal(p: Product) {
  isEditing.value = true
  editingId.value = p.id
  form.value = {
    name: p.name, sku: p.sku, category_id: p.category_id || '',
    description: p.description, price: p.price, cost_price: p.cost_price,
    stock: p.stock, min_stock: p.min_stock, unit: p.unit, brand: p.brand,
    brand_id: p.brand_id || brands.value.find(brand => brand.name.toLowerCase() === p.brand?.toLowerCase())?.id || '',
    variant_name: p.variant_name || '',
    variant_attributes_text: Object.entries(p.variant_attributes || {}).map(([key, value]) => `${key}=${value}`).join(', '),
    image_url: p.image_url, is_active: p.is_active,
  }
  showModal.value = true
}

function closeModal() { showModal.value = false }

function normalizeText(value: string) {
  return value.trim().toLowerCase()
}

function findDuplicateProduct(payload: { sku: string }) {
  const normalizedSku = normalizeText(payload.sku)

  return products.value.find(product => normalizedSku && normalizeText(product.sku) === normalizedSku)
}

function parseVariantAttributes(value: string) {
  const attributes: Record<string, string> = {}
  for (const pair of value.split(',')) {
    const [key, ...rest] = pair.split('=')
    if (!key?.trim() && !rest.length) continue
    if (!key?.trim() || !rest.join('=').trim()) throw new Error('Atribut varian harus memakai format nama=nilai.')
    attributes[key.trim()] = rest.join('=').trim()
  }
  return attributes
}

async function generateQrForProduct(product: Product) {
  const payload = JSON.stringify({
    id: product.id,
    sku: product.sku,
    name: product.name,
    stock: product.stock,
    unit: product.unit,
    category: product.categories?.name || '',
  })
  generatedQrDataUrl.value = await QRCode.toDataURL(payload)
  generatedQrProduct.value = product
}

function printGeneratedQr() {
  if (typeof window !== 'undefined') window.print()
}

async function saveProduct() {
  saving.value = true
  registrationError.value = ''
  try {
    const { variant_attributes_text, ...formValues } = form.value
    const payload = {
      ...formValues,
      brand: brands.value.find(brand => brand.id === form.value.brand_id)?.name || '',
      brand_id: form.value.brand_id || null,
      variant_attributes: parseVariantAttributes(variant_attributes_text),
      category_id: form.value.category_id || null,
    }

    if (isEditing.value && editingId.value) {
      const updated = await updateProduct(editingId.value, payload)
      const idx = products.value.findIndex(p => p.id === editingId.value)
      if (idx !== -1) products.value[idx] = updated
      closeModal()
      return
    }

    const duplicate = findDuplicateProduct(payload)
    if (duplicate) {
      registrationError.value = `SKU "${payload.sku}" sudah digunakan.`
      return
    }

    const created = await createProduct(payload as any)
    products.value.unshift(created)
    await generateQrForProduct(created)
    closeModal()
  } catch (error: any) {
    registrationError.value = error?.message || 'Produk gagal disimpan.'
  } finally {
    saving.value = false
  }
}

async function toggleActive(p: Product) {
  const updated = await updateProduct(p.id, { is_active: !p.is_active })
  const idx = products.value.findIndex(x => x.id === p.id)
  if (idx !== -1) products.value[idx] = updated
}

async function removeProduct(p: Product) {
  if (!window.confirm(`Hapus produk "${p.name}"? Data transaksi produk ini juga akan ikut terhapus.`)) return

  deletingId.value = p.id
  registrationError.value = ''
  try {
    await deleteProduct(p.id)
    products.value = products.value.filter(product => product.id !== p.id)
    if (generatedQrProduct.value?.id === p.id) {
      generatedQrProduct.value = null
      generatedQrDataUrl.value = ''
    }
  } catch (error: any) {
    window.alert(error?.message || 'Produk gagal dihapus.')
  } finally {
    deletingId.value = null
  }
}

async function onCategoryCreated(newCategory: Category) {
  categories.value = [...categories.value, newCategory]
  categories.value.sort((a, b) => a.name.localeCompare(b.name))
}

async function loadData() {
  loading.value = true
  try {
    const [cats, brandRows, prods] = await Promise.all([getCategories(), getBrands(), getProducts()])
    categories.value = cats
    brands.value = brandRows
    products.value = prods
  } finally {
    loading.value = false
  }
}

onMounted(loadData)
</script>

<style scoped>
.toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 20px;
  gap: 16px;
  flex-wrap: wrap;
}
.toolbar-left { display: flex; align-items: center; gap: 12px; flex-wrap: wrap; }
.toolbar-right { display: flex; align-items: center; gap: 8px; }

.search-wrap { position: relative; }
.search-icon { position: absolute; left: 12px; top: 50%; transform: translateY(-50%); color: var(--text-muted); pointer-events: none; }
.search-input { padding-left: 36px; width: 240px; }

.product-name-cell { display: flex; align-items: center; gap: 12px; }
.product-avatar {
  width: 36px;
  height: 36px;
  border-radius: 8px;
  border: 1px solid;
  display: flex;
  align-items: center;
  justify-content: center;
  font-family: var(--font-display);
  font-size: 13px;
  font-weight: 700;
  color: var(--text-secondary);
  flex-shrink: 0;
  background: var(--bg-700);
}

.sku-chip {
  font-family: var(--font-display);
  font-size: 11px;
  padding: 3px 8px;
  background: var(--bg-700);
  border: 1px solid var(--border-color);
  border-radius: 4px;
  color: var(--text-muted);
}

.stock-cell { display: flex; flex-direction: column; align-items: center; gap: 2px; }
.stock-number { font-family: var(--font-display); font-size: 16px; font-weight: 700; }
.stock-ok { color: var(--neon-green); }
.stock-low { color: var(--neon-yellow); }
.stock-zero { color: var(--neon-red); }

.action-btns { display: flex; align-items: center; justify-content: center; gap: 4px; }

.loading-dots {
  display: flex;
  gap: 6px;
  align-items: center;
  justify-content: center;
}
.loading-dots span {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--neon-cyan);
  animation: pulse-glow 1s infinite;
}
.loading-dots span:nth-child(2) { animation-delay: 0.2s; }
.loading-dots span:nth-child(3) { animation-delay: 0.4s; }

.muted { color: var(--text-muted); font-size: 12px; }

.form-error {
  margin-bottom: 12px;
  padding: 10px 12px;
  border-radius: 8px;
  border: 1px solid rgba(255, 95, 95, 0.35);
  background: rgba(255, 95, 95, 0.12);
  color: #ff8f8f;
  font-size: 13px;
}

.generated-qr-card {
  margin-bottom: 20px;
  padding: 16px;
  border-radius: var(--radius-sm);
  border: 1px solid var(--border-color);
  background: var(--bg-700);
}
.generated-qr-title {
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.08em;
  text-transform: uppercase;
  color: var(--text-muted);
  margin-bottom: 10px;
}
.generated-qr-body {
  display: flex;
  gap: 16px;
  align-items: center;
  flex-wrap: wrap;
}
.generated-qr-image {
  width: 130px;
  height: 130px;
  object-fit: contain;
  border-radius: 10px;
  background: white;
  padding: 8px;
}
.generated-qr-info { display: flex; flex-direction: column; gap: 4px; }
.generated-qr-name { font-size: 15px; font-weight: 700; color: var(--text-primary); }
.generated-qr-meta { font-size: 12px; color: var(--text-secondary); }
</style>
