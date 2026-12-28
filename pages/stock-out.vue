<template>
  <div class="animate-slide-up">
    <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>
    <div class="grid-2" style="gap: 24px; align-items: start;">
      <!-- Form -->
      <div class="card">
        <h2 class="section-title" style="margin-bottom: 24px;">
          <span class="title-icon out">▼</span>
          Form Stok Keluar
        </h2>

        <form @submit.prevent="submitStockOut">
          <div class="form-group" style="margin-bottom: 16px;">
            <label class="form-label">Produk *</label>
            <input v-model="productSearch" type="search" class="input" list="stock-out-products" placeholder="Cari dan pilih nama atau SKU produk..." required @input="onProductSearch" />
            <datalist id="stock-out-products">
              <option v-for="p in filteredProducts" :key="p.id" :value="productOption(p)">{{ p.name }} ({{ p.sku }}) - Stok: {{ p.stock }} {{ p.unit }}</option>
            </datalist>
          </div>

          <div v-if="selectedProduct" class="product-info-strip">
            <div class="info-item">
              <span class="info-label">Stok Tersedia</span>
              <span class="info-value" :class="getStockClass(selectedProduct)">
                {{ selectedProduct.stock }} {{ selectedProduct.unit }}
              </span>
            </div>
            <div class="info-item">
              <span class="info-label">Harga Jual</span>
              <span class="info-value" style="color: var(--neon-cyan);">{{ formatCurrency(selectedProduct.price) }}</span>
            </div>
          </div>

          <div v-if="stockError" class="error-alert">
            <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/>
            </svg>
            {{ stockError }}
          </div>

          <div class="grid-2" style="gap: 16px; margin-bottom: 16px;">
            <div class="form-group">
              <label class="form-label">Jumlah *</label>
              <input
                v-model.number="form.quantity"
                type="number"
                class="input"
                required
                min="1"
                :max="selectedProduct?.stock || undefined"
                @input="validateStock"
              />
            </div>
            <div class="form-group">
              <label class="form-label">Harga jual per unit (Rp)</label>
              <input v-model.number="form.price_per_unit" type="number" class="input" min="0" />
            </div>
          </div>

          <div class="form-group" style="margin-bottom: 16px;">
            <label class="form-label">Nomor Referensi</label>
            <input v-model="form.reference" type="text" class="input" placeholder="SO-001 / No. Pesanan..." />
          </div>

          <div class="form-group" style="margin-bottom: 24px;">
            <label class="form-label">Catatan</label>
            <textarea v-model="form.note" class="input" placeholder="Pelanggan, tujuan penggunaan, dll..." />
          </div>

          <div v-if="form.quantity > 0 && form.price_per_unit > 0" class="total-preview">
            <span>Total Nilai</span>
            <span class="total-value" style="color: var(--neon-red);">
              {{ formatCurrency(form.quantity * form.price_per_unit) }}
            </span>
          </div>

          <button type="submit" class="btn btn-danger w-full" style="margin-top: 16px;" :disabled="saving || !!stockError">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="M12 19V5M5 12l7-7 7 7"/>
            </svg>
            {{ saving ? 'Menyimpan...' : 'Catat Stok Keluar' }}
          </button>
        </form>
      </div>

      <!-- Recent stock-out -->
      <div class="card">
        <h2 class="section-title" style="margin-bottom: 20px;">Riwayat Stok Keluar</h2>
        <div v-if="loadingTx" class="skeleton-list">
          <div v-for="i in 6" :key="i" class="skeleton-row"></div>
        </div>
        <div v-else class="tx-list">
          <div v-if="recentTx.length === 0" style="padding: 32px; text-align: center; color: var(--text-muted);">
            Belum ada data stok keluar
          </div>
          <div v-for="tx in recentTx" :key="tx.id" class="tx-row">
            <div class="tx-row-icon out">▼</div>
            <div class="tx-row-info">
              <span class="tx-row-name">{{ tx.products?.name }}</span>
              <span class="tx-row-ref">{{ tx.reference || 'No Ref' }} · {{ tx.note || '—' }}</span>
            </div>
            <div class="tx-row-right">
              <span class="tx-row-qty out">-{{ tx.quantity }} {{ tx.products?.unit }}</span>
              <span class="tx-row-total">{{ formatCurrency(tx.total_price) }}</span>
              <span class="tx-row-date">{{ formatDate(tx.created_at) }}</span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <Teleport to="body">
      <div v-if="showToast" class="toast toast-success animate-slide-up" role="status" aria-live="polite">
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <polyline points="20 6 9 17 4 12"/>
        </svg>
        Stok keluar berhasil dicatat!
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import type { Product } from '~/composables/useInventory'

const { getProducts, getTransactions, createTransaction, formatCurrency, formatDate } = useInventory()

const loadingTx = ref(true)
const saving = ref(false)
const showToast = ref(false)
const stockError = ref('')
const pageError = ref('')
const products = ref<Product[]>([])
const recentTx = ref<any[]>([])
const productSearch = ref('')

const filteredProducts = computed(() => {
  const term = productSearch.value.trim().toLowerCase()
  const list = products.value.filter(product => product.stock > 0)
  if (!term) return list
  return list.filter(product => product.name.toLowerCase().includes(term) || product.sku.toLowerCase().includes(term))
})

const form = ref({
  product_id: '',
  quantity: 1,
  price_per_unit: 0,
  reference: '',
  note: '',
})

const selectedProduct = computed(() => products.value.find(p => p.id === form.value.product_id) || null)

function onProductChange() {
  stockError.value = ''
  if (selectedProduct.value) {
    form.value.price_per_unit = selectedProduct.value.price
    form.value.quantity = 1
  }
}

function productOption(product: Product) {
  return `${product.name} (${product.sku})`
}

function onProductSearch() {
  const value = productSearch.value.trim().toLowerCase()
  const product = products.value.find(item => item.stock > 0 && (productOption(item).toLowerCase() === value || item.name.toLowerCase() === value || item.sku.toLowerCase() === value))
  form.value.product_id = product?.id || ''
  onProductChange()
}

function validateStock() {
  if (selectedProduct.value && form.value.quantity > selectedProduct.value.stock) {
    stockError.value = `Stok tidak mencukupi. Tersedia: ${selectedProduct.value.stock} ${selectedProduct.value.unit}`
  } else {
    stockError.value = ''
  }
}

function getStockClass(p: Product) {
  if (p.stock === 0) return 'stock-zero'
  if (p.stock <= p.min_stock) return 'stock-low'
  return 'stock-ok'
}

async function submitStockOut() {
  if (!form.value.product_id || stockError.value) return
  saving.value = true
  try {
    await createTransaction({
      product_id: form.value.product_id,
      type: 'out',
      quantity: form.value.quantity,
      price_per_unit: form.value.price_per_unit,
      note: form.value.note,
      reference: form.value.reference,
    })
  } catch (error: any) {
    stockError.value = error?.message || 'Transaksi stok keluar gagal disimpan.'
    return
  } finally {
    saving.value = false
  }

  try {
    form.value = { product_id: '', quantity: 1, price_per_unit: 0, reference: '', note: '' }
    productSearch.value = ''
    showToast.value = true
    setTimeout(() => { showToast.value = false }, 3000)
    await Promise.all([loadProducts(), loadTx()])
  } catch (error: any) {
    pageError.value = error?.message || 'Transaksi tersimpan, tetapi data terbaru gagal dimuat.'
  }
}

async function loadProducts() {
  products.value = await getProducts({ active_only: true })
}

async function loadTx() {
  loadingTx.value = true
  try {
    recentTx.value = await getTransactions({ type: 'out', limit: 20 })
  } finally {
    loadingTx.value = false
  }
}

onMounted(async () => {
  try {
    await Promise.all([loadProducts(), loadTx()])
  } catch (error: any) {
    pageError.value = error?.message || 'Data stok keluar gagal dimuat.'
  }
})
</script>

<style scoped>
.section-title {
  font-family: var(--font-display);
  font-size: 13px;
  font-weight: 700;
  color: var(--text-primary);
  text-transform: uppercase;
  letter-spacing: 0.08em;
  display: flex;
  align-items: center;
  gap: 8px;
}
.title-icon {
  width: 24px;
  height: 24px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 10px;
}
.title-icon.in { background: rgba(0,255,136,0.15); color: var(--neon-green); }
.title-icon.out { background: rgba(255,34,68,0.15); color: var(--neon-red); }

.product-info-strip {
  display: flex;
  gap: 16px;
  padding: 12px 16px;
  background: var(--bg-700);
  border-radius: var(--radius-sm);
  border: 1px solid var(--border-color);
  margin-bottom: 16px;
}
.info-item { display: flex; flex-direction: column; gap: 2px; }
.info-label { font-size: 10px; color: var(--text-muted); text-transform: uppercase; }
.info-value { font-family: var(--font-display); font-size: 13px; font-weight: 700; color: var(--text-primary); }
.stock-ok { color: var(--neon-green) !important; }
.stock-low { color: var(--neon-yellow) !important; }
.stock-zero { color: var(--neon-red) !important; }

.error-alert {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 10px 14px;
  background: rgba(255,34,68,0.1);
  border: 1px solid rgba(255,34,68,0.3);
  border-radius: var(--radius-sm);
  color: var(--neon-red);
  font-size: 12px;
  margin-bottom: 16px;
}
.form-error { margin-bottom: 16px; padding: 10px 12px; border: 1px solid rgba(255,95,95,.35); border-radius: var(--radius-sm); background: rgba(255,95,95,.12); color: #ff8f8f; font-size: 13px; }

.total-preview {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  background: rgba(255,34,68,0.06);
  border: 1px solid rgba(255,34,68,0.2);
  border-radius: var(--radius-sm);
  font-size: 13px;
  color: var(--text-secondary);
}
.total-value {
  font-family: var(--font-display);
  font-size: 16px;
  font-weight: 700;
}

.tx-list { display: flex; flex-direction: column; gap: 8px; max-height: 500px; overflow-y: auto; }
.tx-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
  background: var(--bg-700);
  border-radius: var(--radius-sm);
  border: 1px solid rgba(255,34,68,0.08);
}
.tx-row-icon {
  width: 28px;
  height: 28px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 10px;
  flex-shrink: 0;
}
.tx-row-icon.in { background: rgba(0,255,136,0.15); color: var(--neon-green); }
.tx-row-icon.out { background: rgba(255,34,68,0.15); color: var(--neon-red); }
.tx-row-info { flex: 1; display: flex; flex-direction: column; gap: 2px; min-width: 0; }
.tx-row-name { font-size: 12px; color: var(--text-primary); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.tx-row-ref { font-size: 10px; color: var(--text-muted); }
.tx-row-right { display: flex; flex-direction: column; align-items: flex-end; gap: 2px; }
.tx-row-qty { font-family: var(--font-display); font-size: 13px; font-weight: 700; }
.tx-row-qty.in { color: var(--neon-green); }
.tx-row-qty.out { color: var(--neon-red); }
.tx-row-total { font-size: 11px; color: var(--text-secondary); }
.tx-row-date { font-size: 10px; color: var(--text-muted); }

.skeleton-list { display: flex; flex-direction: column; gap: 8px; }
.skeleton-row {
  height: 56px;
  background: linear-gradient(90deg, var(--bg-700) 25%, var(--bg-600) 50%, var(--bg-700) 75%);
  background-size: 200% 100%;
  border-radius: var(--radius-sm);
  animation: shimmer 1.5s infinite;
}
@keyframes shimmer {
  0% { background-position: 200% 0; }
  100% { background-position: -200% 0; }
}

.toast {
  position: fixed;
  bottom: 24px;
  right: 24px;
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px 20px;
  border-radius: var(--radius-md);
  font-size: 13px;
  font-weight: 500;
  z-index: 9999;
}
.toast-success {
  background: var(--bg-700);
  border: 1px solid var(--neon-green);
  color: var(--neon-green);
  box-shadow: 0 0 20px rgba(0,255,136,0.2);
}
</style>
