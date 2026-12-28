<template>
  <div class="animate-slide-up">
    <div class="toolbar">
      <div class="toolbar-left">
        <div class="search-wrap">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="search-icon">
            <circle cx="11" cy="11" r="8"/>
            <line x1="21" y1="21" x2="16.65" y2="16.65"/>
          </svg>
          <input v-model="search" type="text" class="input search-input" placeholder="Cari produk untuk QR..." />
        </div>
      </div>
      <div class="toolbar-right">
        <button class="btn btn-primary" @click="startScanner">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <rect x="3" y="3" width="7" height="7" rx="1"/>
            <rect x="14" y="3" width="7" height="7" rx="1"/>
            <rect x="3" y="14" width="7" height="7" rx="1"/>
            <rect x="14" y="14" width="7" height="7" rx="1"/>
          </svg>
          Scan QR
        </button>
      </div>
    </div>

    <div class="grid-2" style="gap: 20px; align-items: start;">
      <div class="card" style="padding: 20px;">
        <h3 class="section-title">Produk yang tersedia</h3>
        <div v-if="loading" class="skeleton-list">
          <div v-for="i in 4" :key="i" class="skeleton-row"></div>
        </div>
        <div v-else class="product-list">
          <div v-for="product in filteredProducts" :key="product.id" class="product-row">
            <div class="product-info">
              <input v-model="selectedIds" type="checkbox" :value="product.id" :disabled="selectedIds.length >= 6 && !selectedIds.includes(product.id)" aria-label="Pilih produk untuk cetak" />
              <div class="product-copy">
                <div class="product-name">{{ product.name }}</div>
                <div class="product-meta">{{ product.sku }} • {{ product.stock }} {{ product.unit }}</div>
              </div>
            </div>
            <div class="product-actions">
              <button class="btn btn-ghost btn-sm" @click="generateQr(product)">Buat QR</button>
            </div>
          </div>
        </div>
      </div>
      <div class="qr-bulk-toolbar">
        <span>{{ selectedIds.length }} dari 6 produk dipilih</span>
        <button class="btn btn-primary btn-sm" :disabled="selectedIds.length === 0" @click="generateBulkQr">Cetak QR terpilih (maks. 6)</button>
      </div>

      <div class="card" style="padding: 20px;">
        <h3 class="section-title">QR aktif</h3>
        <div v-if="selectedProduct" class="qr-panel">
          <div class="qr-box">
            <img v-if="qrDataUrl" :src="qrDataUrl" alt="QR code" />
            <div v-else class="qr-empty">Pilih produk untuk membuat QR</div>
          </div>
          <div class="qr-details">
            <div class="qr-title">{{ selectedProduct.name }}</div>
            <div class="qr-meta">SKU: {{ selectedProduct.sku }}</div>
            <div class="qr-meta">Stok: {{ selectedProduct.stock }} {{ selectedProduct.unit }}</div>
            <div class="qr-meta">Kategori: {{ selectedProduct.categories?.name || '—' }}</div>
            <button class="btn btn-primary btn-sm" style="margin-top: 8px; width: fit-content;" @click="printQrLabel">
              Cetak label QR
            </button>
          </div>
        </div>
        <div v-else class="qr-empty-panel">Belum ada QR yang dipilih.</div>
      </div>
    </div>

    <div v-if="selectedProduct && qrDataUrl" class="print-only-label">
      <div class="print-label-card">
        <div class="print-label-title">Label Rak Warehouse</div>
        <img :src="qrDataUrl" alt="QR code" class="print-label-qr" />
        <div class="print-label-name">{{ selectedProduct.name }}</div>
        <div class="print-label-meta">SKU: {{ selectedProduct.sku }}</div>
        <div class="print-label-meta">Stok: {{ selectedProduct.stock }} {{ selectedProduct.unit }}</div>
      </div>
    </div>
    <div v-if="bulkQrItems.length" class="bulk-print-labels">
      <img v-for="item in bulkQrItems" :key="item.product.id" :src="item.dataUrl" :alt="`QR ${item.product.name}`" class="bulk-print-qr" />
    </div>

    <div v-if="scannerOpen" class="card scanner-card">
      <div class="section-title">Scanner QR</div>
      <div id="qr-reader" class="scanner-reader"></div>
      <div v-if="scanResult" class="scan-result">
        <strong>Hasil scan:</strong> {{ scanResult }}
      </div>
      <div class="flex gap-3" style="margin-top: 12px;">
        <button class="btn btn-ghost" @click="stopScanner">Tutup</button>
      </div>
    </div>

    <Teleport to="body">
      <div
        v-if="scannedProduct"
        class="modal-overlay animate-fade"
        role="dialog"
        aria-modal="true"
        aria-labelledby="scanned-product-title"
        @click.self="closeScannedProduct"
        @keydown.esc="closeScannedProduct"
      >
        <div class="modal-box scanned-product-modal animate-slide-up">
          <h2 id="scanned-product-title" class="modal-title">Detail Produk</h2>
          <img
            v-if="scannedProduct.image_url"
            :src="scannedProduct.image_url"
            :alt="scannedProduct.name"
            class="scanned-product-image"
          />
          <div v-else class="scanned-product-image scanned-product-image-empty">Gambar tidak tersedia</div>
          <div class="scanned-product-name">{{ scannedProduct.name }}</div>
          <div class="scanned-product-detail">
            <span>Kuantitas tersedia</span>
            <strong>{{ scannedProduct.stock }} {{ scannedProduct.unit }}</strong>
          </div>
          <div class="scanned-product-detail">
            <span>Kategori</span>
            <strong>{{ scannedProduct.category || '—' }}</strong>
          </div>
          <button type="button" class="btn btn-ghost scanned-product-close" @click="closeScannedProduct">Tutup</button>
        </div>
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import type { Product } from '~/composables/useInventory'
import QRCode from 'qrcode'
import { Html5Qrcode } from 'html5-qrcode'

const { getProducts } = useInventory()

const loading = ref(true)
const products = ref<Product[]>([])
const search = ref('')
const selectedProduct = ref<Product | null>(null)
const qrDataUrl = ref('')
const selectedIds = ref<string[]>([])
const bulkQrItems = ref<Array<{ product: Product; dataUrl: string }>>([])
const scannerOpen = ref(false)
const scanResult = ref('')
const scannedProduct = ref<{
  id: string | number
  sku: string
  name: string
  stock: number
  unit: string
  category?: string
  image_url?: string
} | null>(null)
let html5Qrcode: Html5Qrcode | null = null

const filteredProducts = computed(() => {
  const term = search.value.toLowerCase()
  if (!term) return products.value
  return products.value.filter(product =>
    product.name.toLowerCase().includes(term) || product.sku.toLowerCase().includes(term),
  )
})

async function loadProducts() {
  loading.value = true
  try {
    products.value = await getProducts({ active_only: true })
  } finally {
    loading.value = false
  }
}

async function generateQr(product: Product) {
  bulkQrItems.value = []
  selectedProduct.value = product
  qrDataUrl.value = await QRCode.toDataURL(JSON.stringify({
    id: product.id,
    sku: product.sku,
    name: product.name,
    stock: product.stock,
    unit: product.unit,
    category: product.categories?.name || '',
    image_url: product.image_url || '',
  }))
}

async function generateBulkQr() {
  const selected = products.value.filter(product => selectedIds.value.includes(product.id)).slice(0, 6)
  selectedProduct.value = null
  qrDataUrl.value = ''
  bulkQrItems.value = await Promise.all(selected.map(async product => ({
    product,
    dataUrl: await QRCode.toDataURL(JSON.stringify({ id: product.id, sku: product.sku, name: product.name })),
  })))
  if (bulkQrItems.value.length) await printWhenImagesReady()
}

function parseScannedProduct(decodedText: string) {
  try {
    const parsed = JSON.parse(decodedText) as {
      id?: string | number
      sku?: string
      name?: string
      stock?: number
      unit?: string
      category?: string
      image_url?: string
    }

    if (parsed?.sku && parsed?.name) {
      const inventoryProduct = products.value.find(product =>
        product.id === String(parsed.id) || product.sku === parsed.sku,
      )

      return {
        id: inventoryProduct?.id ?? parsed.id ?? parsed.sku,
        sku: inventoryProduct?.sku ?? parsed.sku,
        name: inventoryProduct?.name ?? parsed.name,
        stock: inventoryProduct?.stock ?? parsed.stock ?? 0,
        unit: inventoryProduct?.unit ?? parsed.unit ?? '',
        category: inventoryProduct?.categories?.name ?? parsed.category ?? '',
        image_url: inventoryProduct?.image_url ?? parsed.image_url ?? '',
      }
    }
  } catch {
    return null
  }

  return null
}

function startScanner() {
  scannerOpen.value = true
  scanResult.value = ''
  scannedProduct.value = null

  nextTick(() => {
    html5Qrcode = new Html5Qrcode('qr-reader')
    html5Qrcode.start(
      { facingMode: 'environment' },
      { fps: 10, qrbox: { width: 250, height: 250 } },
      async (decodedText) => {
        const parsedProduct = parseScannedProduct(decodedText)
        scannedProduct.value = parsedProduct
        scanResult.value = parsedProduct
          ? `${parsedProduct.name} • ${parsedProduct.sku}`
          : decodedText
        await html5Qrcode?.stop()
        scannerOpen.value = false
      },
      () => {},
    ).catch(() => {
      scanResult.value = 'Gagal membuka kamera. Pastikan izin kamera sudah aktif.'
    })
  })
}

async function stopScanner() {
  if (html5Qrcode) {
    await html5Qrcode.stop().catch(() => {})
    html5Qrcode = null
  }
  scannerOpen.value = false
}

function closeScannedProduct() {
  scannedProduct.value = null
}

async function printQrLabel() {
  if (typeof window !== 'undefined') await printWhenImagesReady()
}

async function printWhenImagesReady() {
  await nextTick()
  const images = Array.from(document.querySelectorAll<HTMLImageElement>('.print-label-qr'))
  await Promise.all(images.map(async image => {
    if (image.complete && image.naturalWidth > 0) return
    await new Promise<void>((resolve) => {
      image.addEventListener('load', () => resolve(), { once: true })
      image.addEventListener('error', () => resolve(), { once: true })
    })
    if (typeof image.decode === 'function') await image.decode().catch(() => {})
  }))
  window.print()
}

onMounted(loadProducts)

onBeforeUnmount(stopScanner)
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
.search-input { padding-left: 36px; width: 280px; }
.section-title {
  font-family: var(--font-display);
  font-size: 12px;
  font-weight: 700;
  color: var(--text-primary);
  text-transform: uppercase;
  letter-spacing: 0.08em;
  margin-bottom: 14px;
}
.product-list { display: flex; flex-direction: column; gap: 10px; }
.product-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px;
  border-radius: var(--radius-sm);
  background: var(--bg-700);
  border: 1px solid var(--border-color);
}
.product-info { display: flex; align-items: center; gap: 10px; min-width: 0; }
.product-info input[type='checkbox'] { width: 16px; height: 16px; flex: 0 0 auto; accent-color: var(--neon-cyan); cursor: pointer; }
.product-copy { min-width: 0; }
.product-name { font-size: 13px; color: var(--text-primary); font-weight: 600; }
.product-meta { font-size: 11px; color: var(--text-muted); }
.product-actions { display: flex; align-items: center; }
.qr-panel { display: flex; flex-direction: column; gap: 16px; }
.qr-box {
  min-height: 260px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1px dashed var(--border-color);
  border-radius: var(--radius-sm);
  background: var(--bg-700);
  padding: 16px;
}
.qr-box img { width: 220px; height: 220px; object-fit: contain; }
.qr-empty, .qr-empty-panel { color: var(--text-muted); font-size: 13px; }
.qr-details { display: flex; flex-direction: column; gap: 6px; }
.qr-title { font-size: 15px; font-weight: 700; color: var(--text-primary); }
.qr-meta { font-size: 12px; color: var(--text-secondary); }
.scanner-card { margin-top: 20px; }
.scanner-reader { width: 100%; min-height: 320px; border-radius: var(--radius-sm); overflow: hidden; background: var(--bg-700); }
.scan-result { margin-top: 12px; color: var(--neon-cyan); font-size: 13px; }
.scanned-product-modal { max-width: 420px; }
.scanned-product-image {
  display: block;
  width: 100%;
  height: 220px;
  margin-bottom: 20px;
  border-radius: var(--radius-sm);
  object-fit: contain;
  background: var(--bg-800);
}
.scanned-product-image-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--text-muted);
  font-size: 13px;
}
.scanned-product-name { margin-bottom: 16px; font-size: 18px; font-weight: 700; color: var(--text-primary); }
.scanned-product-detail {
  display: flex;
  justify-content: space-between;
  gap: 16px;
  padding: 12px 0;
  border-top: 1px solid var(--border-color);
  color: var(--text-secondary);
  font-size: 13px;
}
.scanned-product-detail strong { color: var(--text-primary); text-align: right; }
.scanned-product-close { width: 100%; margin-top: 20px; }
.print-only-label { display: none; }
.bulk-print-labels { display: none; }
.bulk-print-qr { display: block; width: 100%; height: 100%; object-fit: contain; }
.qr-bulk-toolbar { display: flex; justify-content: space-between; align-items: center; margin-top: 12px; color: var(--text-muted); font-size: 12px; }
.print-label-card {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 24px;
  border: 1px solid #111827;
  border-radius: 12px;
  width: 320px;
  margin: 0 auto;
  text-align: center;
  background: white;
  color: #111827;
}
.print-label-title { font-size: 12px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.2em; margin-bottom: 12px; }
.print-label-qr { width: 220px; height: 220px; object-fit: contain; margin-bottom: 12px; }
.print-label-name { font-size: 18px; font-weight: 700; margin-bottom: 6px; }
.print-label-meta { font-size: 13px; color: #4b5563; }
.skeleton-list { display: flex; flex-direction: column; gap: 8px; }
.skeleton-row {
  height: 48px;
  background: linear-gradient(90deg, var(--bg-700) 25%, var(--bg-600) 50%, var(--bg-700) 75%);
  background-size: 200% 100%;
  border-radius: var(--radius-sm);
  animation: shimmer 1.5s infinite;
}
@keyframes shimmer {
  0% { background-position: 200% 0; }
  100% { background-position: -200% 0; }
}

@media print {
  @page { size: A4 portrait; margin: 10mm; }

  body {
    background: white !important;
    color: #111827 !important;
  }

  .toolbar,
  .card:not(.print-label-card),
  .scanner-card,
  .product-list,
  .qr-panel,
  .qr-empty-panel {
    display: none !important;
  }

  .print-only-label {
    display: block !important;
  }

  .print-label-card {
    box-shadow: none !important;
    border: 1px solid #111827;
  }

  .bulk-print-labels { display: grid !important; grid-template-columns: repeat(2, 1fr); grid-template-rows: repeat(3, 1fr); gap: 8mm; width: 190mm; min-height: 277mm; }
  .bulk-print-qr { width: 87mm; height: 86mm; object-fit: contain; page-break-inside: avoid; }
  .print-only-label .print-label-card { border: 0; padding: 0; width: 190mm; height: 277mm; }
  .print-only-label .print-label-title,
  .print-only-label .print-label-name,
  .print-only-label .print-label-meta { display: none; }
  .print-only-label .print-label-qr { width: 90mm; height: 90mm; margin: 0; }
  .qr-bulk-toolbar { display: none !important; }
}
</style>
