<template>
  <div class="animate-slide-up">
    <div class="page-intro">
      <div>
        <h2 class="section-title">Pembelian &amp; Stok Masuk</h2>
        <p class="muted">Kelola invoice supplier, pajak, posting stok, dan pembayaran jatuh tempo.</p>
      </div>
      <div class="tab-list">
        <button :class="['tab-button', { active: activeTab === 'new' }]" @click="activeTab = 'new'">Pembelian Baru</button>
        <button :class="['tab-button', { active: activeTab === 'reports' }]" @click="activeTab = 'reports'">Laporan Pembelian</button>
        <button :class="['tab-button', { active: activeTab === 'due' }]" @click="activeTab = 'due'">
          Jatuh Tempo <span v-if="dueInvoices.length" class="due-count">{{ dueInvoices.length }}</span>
        </button>
      </div>
    </div>

    <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>

    <section v-if="activeTab === 'new'" class="card purchase-form">
      <h3 class="card-title">Invoice Pembelian Distributor</h3>
      <form @submit.prevent="submitPurchase">
        <div class="form-grid">
          <div class="form-group">
            <label class="form-label">Supplier *</label>
            <select v-model="form.supplier_id" class="input" required>
              <option value="">Pilih supplier</option>
              <option v-for="supplier in suppliers" :key="supplier.id" :value="supplier.id">{{ supplier.name }}</option>
            </select>
            <button v-if="canManageSuppliers()" type="button" class="text-button" @click="showSupplierForm = !showSupplierForm">
              {{ showSupplierForm ? 'Tutup form supplier' : '+ Tambah supplier' }}
            </button>
          </div>
          <div class="form-group">
            <label class="form-label">Nomor Invoice / Referensi</label>
            <input v-model="form.reference" class="input" placeholder="INV-001" />
          </div>
          <div class="form-group">
            <label class="form-label">Jatuh Tempo</label>
            <input v-model="form.due_date" class="input" type="date" />
          </div>
        </div>

        <div v-if="showSupplierForm && canManageSuppliers()" class="supplier-form">
          <div class="form-group">
            <label class="form-label">Nama Supplier *</label>
            <input v-model="supplierForm.name" class="input" required placeholder="Nama distributor" />
          </div>
          <div class="form-group">
            <label class="form-label">Telepon</label>
            <input v-model="supplierForm.phone" class="input" type="tel" placeholder="Nomor telepon" />
          </div>
          <div class="form-group">
            <label class="form-label">Alamat</label>
            <input v-model="supplierForm.address" class="input" placeholder="Alamat supplier" />
          </div>
          <button type="button" class="btn btn-ghost btn-sm" :disabled="savingSupplier" @click="saveSupplier">
            {{ savingSupplier ? 'Menyimpan...' : 'Simpan Supplier' }}
          </button>
        </div>

        <div class="items-heading">
          <h3 class="card-title">Produk dibeli</h3>
          <button type="button" class="btn btn-ghost btn-sm" @click="addItem">+ Tambah Produk</button>
        </div>
        <div v-for="(item, index) in form.items" :key="index" class="purchase-line">
          <div class="form-group">
            <label class="form-label">Produk *</label>
            <select v-model="item.product_id" class="input" required @change="setDefaultPrice(index)">
              <option value="">Pilih produk</option>
              <option v-for="product in products" :key="product.id" :value="product.id">{{ product.name }} · {{ product.sku }}</option>
            </select>
          </div>
          <div class="form-group">
            <label class="form-label">Kuantitas *</label>
            <input v-model.number="item.quantity" class="input" type="number" min="1" step="1" required />
          </div>
          <div class="form-group">
            <label class="form-label">Harga Modal / Unit (Rp) *</label>
            <input v-model.number="item.price_per_unit" class="input" type="number" min="0" step="0.01" required />
          </div>
          <button v-if="form.items.length > 1" type="button" class="btn btn-danger btn-sm remove-line" aria-label="Hapus produk" @click="removeItem(index)">Hapus</button>
        </div>

        <div class="form-grid tax-grid">
          <div class="form-group">
            <label class="form-label">Jenis Pajak ICOS</label>
            <select v-model="form.tax_type" class="input">
              <option value="percent">Persentase (%)</option>
              <option value="nominal">Nominal (Rp)</option>
            </select>
          </div>
          <div class="form-group">
            <label class="form-label">{{ form.tax_type === 'percent' ? 'Pajak ICOS (%)' : 'Pajak ICOS (Rp)' }}</label>
            <input v-model.number="form.tax_value" class="input" type="number" min="0" step="0.01" required />
          </div>
          <div class="form-group">
            <label class="form-label">Catatan</label>
            <input v-model="form.note" class="input" placeholder="Catatan invoice" />
          </div>
        </div>

        <div class="totals">
          <div><span>Subtotal</span><strong>{{ formatCurrency(subtotal) }}</strong></div>
          <div><span>Pajak ICOS</span><strong>{{ formatCurrency(taxAmount) }}</strong></div>
          <div class="grand-total"><span>Total Invoice</span><strong>{{ formatCurrency(totalAmount) }}</strong></div>
        </div>
        <p class="muted workflow-note">Invoice baru tersimpan sebagai laporan draft dan stok pending. Stok baru bertambah setelah laporan diposting dan status pembelian menjadi success.</p>
        <div v-if="formError" class="form-error" role="alert">{{ formError }}</div>
        <button type="submit" class="btn btn-success" :disabled="saving">
          {{ saving ? 'Menyimpan...' : 'Simpan Invoice sebagai Draft' }}
        </button>
      </form>
    </section>

    <section v-else-if="activeTab === 'reports'" class="invoice-list">
      <div v-if="loading" class="card muted">Memuat laporan pembelian...</div>
      <div v-else-if="invoices.length === 0" class="card muted">Belum ada invoice pembelian.</div>
      <article v-for="invoice in invoices" :key="invoice.id" class="card invoice-card">
        <div class="invoice-header">
          <div>
            <h3 class="invoice-title">{{ invoice.suppliers?.name || 'Supplier' }}</h3>
            <div class="muted">{{ invoice.reference || 'Tanpa nomor invoice' }} · {{ formatDate(invoice.created_at) }}</div>
            <div v-if="invoice.due_date" class="muted">Jatuh tempo: {{ formatDueDate(invoice.due_date) }}</div>
          </div>
          <div class="status-badges">
            <span :class="invoice.status === 'success' ? 'badge badge-green' : 'badge badge-yellow'">
              {{ invoice.status === 'success' ? 'Success' : 'Pending' }}
            </span>
            <span :class="invoice.report_status === 'posted' ? 'badge badge-cyan' : 'badge badge-yellow'">
              {{ invoice.report_status === 'posted' ? 'Posted' : 'Draft' }}
            </span>
          </div>
        </div>

        <div class="invoice-items">
          <div v-for="item in invoice.purchase_invoice_items || []" :key="item.id" class="invoice-item">
            <span class="item-name">{{ item.products?.name }} <small>({{ item.products?.sku }})</small></span>
            <span class="item-quantity">{{ item.quantity }} {{ item.products?.unit }}</span>
            <label class="price-edit">
              <span>Harga/unit</span>
              <input v-model.number="item.price_per_unit" class="input" type="number" min="0" step="0.01" aria-label="Harga per unit" />
            </label>
          </div>
        </div>

        <div class="invoice-footer">
          <div class="tax-edit">
            <label class="form-label">Pajak ICOS</label>
            <select v-model="invoice.tax_type" class="input">
              <option value="percent">Persen</option>
              <option value="nominal">Nominal</option>
            </select>
            <input v-model.number="invoice.tax_value" class="input" type="number" min="0" step="0.01" aria-label="Nilai pajak" />
            <button class="btn btn-ghost btn-sm" :disabled="savingInvoiceId === invoice.id" @click="savePrices(invoice)">
              Simpan Harga
            </button>
          </div>
          <div class="invoice-total">
            <span>Subtotal {{ formatCurrency(invoice.subtotal) }}</span>
            <span>Pajak {{ formatCurrency(invoice.tax_amount) }}</span>
            <strong>Total {{ formatCurrency(invoice.total_amount) }}</strong>
          </div>
        </div>

        <div class="status-controls">
          <label class="form-group">
            <span class="form-label">Status pembelian</span>
            <select v-model="statusEdits[invoice.id].status" class="input">
              <option value="pending">Pending</option>
              <option value="success">Success</option>
            </select>
          </label>
          <label class="form-group">
            <span class="form-label">Status laporan</span>
            <select v-model="statusEdits[invoice.id].report_status" class="input">
              <option value="draft">Draft</option>
              <option value="posted">Posting</option>
            </select>
          </label>
          <button class="btn btn-primary btn-sm" :disabled="savingInvoiceId === invoice.id" @click="saveStatus(invoice)">
            {{ savingInvoiceId === invoice.id ? 'Menyimpan...' : 'Simpan Status' }}
          </button>
        </div>
        <p class="muted invoice-note">
          Kuantitas invoice tidak dapat diedit. Status success + laporan posted akan menambahkan stok.
          <span v-if="invoice.stock_applied">Stok invoice ini sudah masuk.</span>
        </p>
      </article>
    </section>

    <section v-else class="card">
      <div class="due-heading">
        <div>
          <h3 class="card-title">Invoice Belum Dibayar</h3>
          <p class="muted">Invoice yang sudah diposting dan memiliki tanggal jatuh tempo.</p>
        </div>
        <span class="badge badge-yellow">{{ dueInvoices.length }} invoice</span>
      </div>
      <div v-if="loading" class="muted">Memuat invoice...</div>
      <div v-else-if="dueInvoices.length === 0" class="empty-state">Tidak ada invoice jatuh tempo yang belum dibayar.</div>
      <div v-for="invoice in dueInvoices" :key="invoice.id" class="due-row">
        <div>
          <strong>{{ invoice.suppliers?.name || 'Supplier' }}</strong>
          <div class="muted">{{ invoice.reference || 'Tanpa nomor invoice' }} · Jatuh tempo {{ formatDueDate(invoice.due_date!) }}</div>
        </div>
        <strong class="due-total">{{ formatCurrency(invoice.total_amount) }}</strong>
        <button class="btn btn-success btn-sm" :disabled="savingInvoiceId === invoice.id" @click="markPaid(invoice)">
          {{ savingInvoiceId === invoice.id ? 'Menyimpan...' : 'Tandai Dibayar' }}
        </button>
      </div>
    </section>
  </div>
</template>

<script setup lang="ts">
import type { Product, PurchaseInvoice, Supplier } from '~/composables/useInventory'

const {
  getProducts, getSuppliers, createSupplier, getPurchaseInvoices, createPurchaseInvoice,
  updatePurchaseStatus, updatePurchasePrices, updatePurchasePaymentStatus, formatCurrency, formatDate,
} = useInventory()
const { canManageSuppliers } = usePermissionSystem()

const activeTab = ref<'new' | 'reports' | 'due'>('new')
const loading = ref(true)
const saving = ref(false)
const savingSupplier = ref(false)
const savingInvoiceId = ref('')
const showSupplierForm = ref(false)
const pageError = ref('')
const formError = ref('')
const products = ref<Product[]>([])
const suppliers = ref<Supplier[]>([])
const invoices = ref<PurchaseInvoice[]>([])
const statusEdits = reactive<Record<string, { status: PurchaseInvoice['status']; report_status: PurchaseInvoice['report_status'] }>>({})
const supplierForm = reactive({ name: '', phone: '', address: '' })
const form = reactive({
  supplier_id: '',
  reference: '',
  due_date: '',
  note: '',
  tax_type: 'percent' as 'percent' | 'nominal',
  tax_value: 11,
  items: [{ product_id: '', quantity: 1, price_per_unit: 0 }],
})

const subtotal = computed(() => form.items.reduce((sum, item) => sum + Number(item.quantity || 0) * Number(item.price_per_unit || 0), 0))
const taxAmount = computed(() => form.tax_type === 'percent' ? Math.round(subtotal.value * Number(form.tax_value || 0)) / 100 : Number(form.tax_value || 0))
const totalAmount = computed(() => subtotal.value + taxAmount.value)
const dueInvoices = computed(() => invoices.value
  .filter(invoice => invoice.payment_status === 'unpaid' && invoice.report_status === 'posted' && invoice.due_date)
  .sort((a, b) => (a.due_date || '').localeCompare(b.due_date || '')))

function formatDueDate(date: string) {
  return new Date(`${date}T00:00:00`).toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' })
}

function setDefaultPrice(index: number) {
  const product = products.value.find(item => item.id === form.items[index]?.product_id)
  if (product && form.items[index]) form.items[index].price_per_unit = Number(product.cost_price || 0)
}

function addItem() {
  form.items.push({ product_id: '', quantity: 1, price_per_unit: 0 })
}

function removeItem(index: number) {
  if (form.items.length > 1) form.items.splice(index, 1)
}

async function saveSupplier() {
  if (!supplierForm.name.trim()) return
  savingSupplier.value = true
  formError.value = ''
  try {
    const supplier = await createSupplier(supplierForm)
    suppliers.value = [...suppliers.value, supplier].sort((a, b) => a.name.localeCompare(b.name))
    form.supplier_id = supplier.id
    supplierForm.name = ''
    supplierForm.phone = ''
    supplierForm.address = ''
    showSupplierForm.value = false
  } catch (error: any) {
    formError.value = error?.message || 'Supplier gagal disimpan.'
  } finally {
    savingSupplier.value = false
  }
}

async function submitPurchase() {
  formError.value = ''
  if (!form.supplier_id) {
    formError.value = 'Pilih supplier terlebih dahulu.'
    return
  }
  if (form.items.some(item => !item.product_id || !Number.isInteger(item.quantity) || item.quantity < 1 || item.price_per_unit < 0)) {
    formError.value = 'Pastikan setiap produk, kuantitas, dan harga sudah diisi dengan benar.'
    return
  }
  if (form.tax_value < 0) {
    formError.value = 'Nilai pajak tidak boleh kurang dari nol.'
    return
  }

  saving.value = true
  try {
    await createPurchaseInvoice({
      supplier_id: form.supplier_id,
      reference: form.reference,
      note: form.note,
      tax_type: form.tax_type,
      tax_value: form.tax_value,
      due_date: form.due_date || null,
      items: form.items.map(item => ({ ...item })),
    })
    form.reference = ''
    form.due_date = ''
    form.note = ''
    form.items = [{ product_id: '', quantity: 1, price_per_unit: 0 }]
    await loadData()
    activeTab.value = 'reports'
  } catch (error: any) {
    formError.value = error?.message || 'Invoice pembelian gagal disimpan.'
  } finally {
    saving.value = false
  }
}

async function saveStatus(invoice: PurchaseInvoice) {
  savingInvoiceId.value = invoice.id
  pageError.value = ''
  const status = statusEdits[invoice.id]
  try {
    await updatePurchaseStatus(invoice.id, status.status, status.report_status)
    await loadData()
  } catch (error: any) {
    pageError.value = error?.message || 'Status invoice gagal diperbarui.'
  } finally {
    savingInvoiceId.value = ''
  }
}

async function savePrices(invoice: PurchaseInvoice) {
  savingInvoiceId.value = invoice.id
  pageError.value = ''
  try {
    await updatePurchasePrices(invoice)
    await loadData()
  } catch (error: any) {
    pageError.value = error?.message || 'Harga invoice gagal diperbarui.'
    await loadData()
  } finally {
    savingInvoiceId.value = ''
  }
}

async function markPaid(invoice: PurchaseInvoice) {
  savingInvoiceId.value = invoice.id
  pageError.value = ''
  try {
    await updatePurchasePaymentStatus(invoice.id, 'paid')
    await loadData()
  } catch (error: any) {
    pageError.value = error?.message || 'Status pembayaran gagal diperbarui.'
  } finally {
    savingInvoiceId.value = ''
  }
}

async function loadData() {
  loading.value = true
  pageError.value = ''
  try {
    const [productRows, supplierRows, invoiceRows] = await Promise.all([
      getProducts({ active_only: true }),
      getSuppliers(),
      getPurchaseInvoices(),
    ])
    products.value = productRows
    suppliers.value = supplierRows
    invoices.value = invoiceRows
    for (const invoice of invoiceRows) {
      statusEdits[invoice.id] = { status: invoice.status, report_status: invoice.report_status }
    }
  } catch (error: any) {
    pageError.value = error?.message || 'Data pembelian gagal dimuat.'
  } finally {
    loading.value = false
  }
}

onMounted(loadData)
</script>

<style scoped>
.page-intro { display: flex; align-items: flex-start; justify-content: space-between; gap: 20px; flex-wrap: wrap; margin-bottom: 20px; }
.section-title, .card-title { margin: 0; color: var(--text-primary); font-family: var(--font-display); font-size: 14px; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; }
.muted { color: var(--text-muted); font-size: 12px; }
.page-intro .muted, .workflow-note, .invoice-note { margin: 6px 0 0; }
.tab-list { display: flex; gap: 6px; flex-wrap: wrap; }
.tab-button { padding: 9px 13px; border: 1px solid var(--border-color); border-radius: var(--radius-sm); background: var(--bg-800); color: var(--text-secondary); cursor: pointer; font-size: 12px; }
.tab-button.active { border-color: var(--neon-cyan); color: var(--neon-cyan); background: rgba(0,204,255,.08); }
.due-count { margin-left: 4px; padding: 2px 6px; border-radius: 20px; background: rgba(255,204,0,.15); color: var(--neon-yellow); }
.purchase-form { max-width: 1000px; }
.purchase-form > .card-title { margin-bottom: 20px; }
.form-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; margin-bottom: 16px; }
.form-group { display: flex; flex-direction: column; gap: 6px; min-width: 0; }
.form-label { color: var(--text-secondary); font-size: 11px; }
.text-button { align-self: flex-start; border: 0; padding: 3px 0; background: none; color: var(--neon-cyan); cursor: pointer; font-size: 11px; }
.text-button:hover:not(:disabled) { color: var(--text-primary); }
.supplier-form { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)) auto; align-items: end; gap: 12px; padding: 14px; margin: 8px 0 22px; background: var(--bg-700); border: 1px solid var(--border-color); border-radius: var(--radius-sm); }
.items-heading { display: flex; justify-content: space-between; align-items: center; margin: 18px 0 12px; }
.purchase-line { display: grid; grid-template-columns: minmax(200px, 2fr) minmax(100px, .7fr) minmax(180px, 1.2fr) auto; gap: 12px; align-items: end; padding: 12px; margin-bottom: 8px; border: 1px solid var(--border-color); border-radius: var(--radius-sm); background: var(--bg-700); }
.remove-line { margin-bottom: 1px; }
.tax-grid { margin-top: 20px; }
.totals { display: grid; gap: 8px; margin: 8px 0 14px auto; max-width: 330px; }
.totals > div { display: flex; justify-content: space-between; gap: 20px; color: var(--text-secondary); font-size: 12px; }
.totals .grand-total { padding-top: 8px; border-top: 1px solid var(--border-color); color: var(--text-primary); font-size: 14px; }
.workflow-note { margin: 12px 0 16px; }
.invoice-list { display: grid; gap: 14px; }
.invoice-card { padding: 18px; }
.invoice-header, .invoice-footer, .due-heading { display: flex; align-items: flex-start; justify-content: space-between; gap: 16px; }
.invoice-title { margin: 0 0 5px; color: var(--text-primary); font-size: 14px; }
.status-badges { display: flex; gap: 6px; flex-wrap: wrap; }
.invoice-items { display: grid; gap: 8px; padding: 14px 0; margin-top: 10px; border-top: 1px solid var(--border-color); border-bottom: 1px solid var(--border-color); }
.invoice-item { display: grid; grid-template-columns: minmax(180px, 1fr) minmax(100px, .4fr) minmax(180px, .7fr); gap: 14px; align-items: center; }
.item-name { color: var(--text-primary); font-size: 12px; }
.item-name small { color: var(--text-muted); }
.item-quantity { color: var(--text-secondary); font-size: 12px; }
.price-edit { display: flex; align-items: center; gap: 8px; color: var(--text-muted); font-size: 11px; }
.invoice-footer { align-items: end; padding: 14px 0; }
.tax-edit { display: flex; align-items: end; gap: 8px; flex-wrap: wrap; }
.tax-edit .form-label { align-self: center; }
.tax-edit select { width: 100px; }
.tax-edit input { width: 120px; }
.invoice-total { display: grid; gap: 4px; text-align: right; color: var(--text-secondary); font-size: 11px; }
.invoice-total strong { color: var(--neon-green); font-size: 14px; }
.status-controls { display: flex; align-items: end; gap: 12px; padding-top: 12px; border-top: 1px solid var(--border-color); }
.status-controls .form-group { width: 160px; }
.invoice-note { margin-top: 10px; }
.due-heading { align-items: center; margin-bottom: 14px; }
.due-heading .muted { margin: 5px 0 0; }
.due-row { display: grid; grid-template-columns: minmax(180px, 1fr) auto auto; align-items: center; gap: 18px; padding: 14px 0; border-top: 1px solid var(--border-color); }
.due-row .muted { margin-top: 4px; }
.due-total { color: var(--neon-yellow); }
.empty-state { padding: 30px 0; color: var(--text-muted); text-align: center; font-size: 13px; }
.form-error { padding: 10px 12px; margin: 12px 0; border: 1px solid rgba(255,95,95,.35); border-radius: 8px; background: rgba(255,95,95,.12); color: #ff8f8f; font-size: 13px; }
.badge { display: inline-flex; align-items: center; padding: 4px 8px; border: 1px solid currentColor; border-radius: 99px; font-size: 10px; }
.badge-green { color: var(--neon-green); }
.badge-yellow { color: var(--neon-yellow); }
.badge-cyan { color: var(--neon-cyan); }

@media (max-width: 760px) {
  .form-grid, .supplier-form { grid-template-columns: 1fr; }
  .purchase-line { grid-template-columns: 1fr 1fr; }
  .purchase-line .form-group:first-child { grid-column: 1 / -1; }
  .remove-line { justify-self: start; }
  .invoice-footer { align-items: flex-start; flex-direction: column; }
  .invoice-total { text-align: left; }
  .status-controls { align-items: stretch; flex-wrap: wrap; }
  .status-controls .form-group { flex: 1; min-width: 130px; }
}

@media (max-width: 480px) {
  .invoice-header { flex-direction: column; }
  .invoice-item { grid-template-columns: 1fr auto; }
  .price-edit { grid-column: 1 / -1; }
  .due-row { grid-template-columns: 1fr auto; }
  .due-total { grid-column: 1; grid-row: 2; }
  .due-row .btn { grid-column: 2; grid-row: 1 / 3; }
  .tab-button { padding: 8px 9px; }
}
</style>
