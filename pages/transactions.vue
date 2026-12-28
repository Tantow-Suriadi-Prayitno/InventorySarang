<template>
  <div class="animate-slide-up">
    <!-- Filters toolbar -->
    <div class="toolbar">
      <div class="toolbar-left">
        <div class="type-tabs">
          <button :class="['type-tab', typeFilter === '' && 'tab-active']" @click="typeFilter = ''">Semua</button>
          <button :class="['type-tab', 'tab-in', typeFilter === 'in' && 'tab-active tab-in-active']" @click="typeFilter = 'in'">Stok Masuk</button>
          <button :class="['type-tab', 'tab-out', typeFilter === 'out' && 'tab-active tab-out-active']" @click="typeFilter = 'out'">Stok Keluar</button>
        </div>
        <select v-model="productFilter" class="input" style="width: 200px;">
          <option value="">Semua Produk</option>
          <option v-for="p in products" :key="p.id" :value="p.id">{{ p.name }}</option>
        </select>
      </div>
      <div class="toolbar-right">
        <div class="tx-summary">
          <div class="tx-summary-item">
            <span class="tx-sum-label">Total Masuk</span>
            <span class="tx-sum-value" style="color: var(--neon-green);">{{ formatCurrency(totalIn) }}</span>
          </div>
          <div class="tx-divider"></div>
          <div class="tx-summary-item">
            <span class="tx-sum-label">Total Keluar</span>
            <span class="tx-sum-value" style="color: var(--neon-red);">{{ formatCurrency(totalOut) }}</span>
          </div>
        </div>
      </div>
    </div>

    <div v-if="pageError" class="form-error" role="alert">{{ pageError }}</div>

    <!-- Transactions table -->
    <div class="card transaction-card">
      <div class="table-wrap">
        <table>
          <thead>
            <tr>
              <th>Referensi</th>
              <th>Produk</th>
              <th style="text-align: center;">Tipe</th>
              <th style="text-align: center;">Kuantitas</th>
              <th style="text-align: right;">Harga/Unit</th>
              <th style="text-align: right;">Total</th>
              <th>Catatan</th>
              <th>Tanggal</th>
              <th>Aksi</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="loading">
              <td colspan="9" style="text-align: center; padding: 64px; color: var(--text-muted);">
                <div class="loading-dots">
                  <span></span><span></span><span></span>
                </div>
              </td>
            </tr>
            <tr v-else-if="filteredTransactions.length === 0">
              <td colspan="8" style="text-align: center; padding: 64px; color: var(--text-muted);">
                Tidak ada transaksi ditemukan
              </td>
            </tr>
            <tr v-for="tx in filteredTransactions" :key="tx.id">
              <td>
                <span class="ref-chip">{{ tx.reference || '—' }}</span>
              </td>
              <td>
                <div>
                  <div style="font-weight: 500; font-size: 13px;">{{ tx.products?.name }}</div>
                  <div style="font-size: 11px; color: var(--text-muted);">{{ tx.products?.sku }}</div>
                </div>
              </td>
              <td style="text-align: center;">
                <span :class="tx.type === 'in' ? 'tx-badge tx-badge-in' : 'tx-badge tx-badge-out'">
                  {{ tx.type === 'in' ? '▲ Masuk' : '▼ Keluar' }}
                </span>
              </td>
              <td style="text-align: center;">
                <span :class="tx.type === 'in' ? 'qty-in' : 'qty-out'" style="font-family: var(--font-display); font-weight: 700; font-size: 15px;">
                  {{ tx.type === 'in' ? '+' : '-' }}{{ tx.quantity }}
                </span>
                <span style="font-size: 11px; color: var(--text-muted); display: block;">{{ tx.products?.unit }}</span>
              </td>
              <td style="text-align: right; color: var(--text-secondary);">{{ formatCurrency(tx.price_per_unit) }}</td>
              <td style="text-align: right; font-family: var(--font-display); font-size: 13px;" :class="tx.type === 'in' ? 'text-green' : 'text-red'">
                {{ formatCurrency(tx.total_price) }}
              </td>
              <td style="color: var(--text-secondary); max-width: 160px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;">
                {{ tx.note || '—' }}
              </td>
              <td style="color: var(--text-muted); font-size: 12px; white-space: nowrap;">
                {{ formatDate(tx.created_at) }}
              </td>
              <td><button v-if="canEditTransactions() && !tx.purchase_invoice_item_id" class="btn btn-ghost btn-sm" @click="openEdit(tx)">Edit</button><span v-else class="muted">{{ tx.purchase_invoice_item_id ? 'Invoice' : '-' }}</span></td>
            </tr>
          </tbody>
        </table>
      </div>
      <div v-if="!loading && filteredTransactions.length > 0" class="table-footer">
        <span>Menampilkan {{ filteredTransactions.length }} dari {{ transactions.length }} transaksi</span>
      </div>
    </div>

    <div v-if="canEditTransactions()" class="card log-card">
      <div class="flex items-center justify-between"><h3 class="chart-title">Log perubahan stock masuk & keluar</h3><button class="btn btn-ghost btn-sm" @click="loadLogs">Refresh</button></div>
      <div v-if="logs.length === 0" class="muted">Belum ada perubahan yang tercatat.</div>
      <div v-for="log in logs" :key="log.id" class="log-row">
        <span class="badge badge-yellow">{{ log.action === 'updated' ? 'Diedit' : 'Dibuat' }}</span>
        <span>{{ log.transactions?.products?.name || 'Produk' }}</span>
        <span class="log-actor">{{ log.action === 'updated' ? 'Diedit oleh' : 'Dicatat oleh' }}: {{ log.changed_by_email || 'Email tidak tersedia' }}</span>
        <span class="muted">{{ formatDate(log.created_at) }}</span>
      </div>
    </div>

    <Teleport to="body">
      <div v-if="editingTx" class="modal-overlay" @click.self="editingTx = null">
        <div class="modal-box">
          <h2 class="modal-title">Edit transaksi</h2>
          <div class="form-group"><label class="form-label">Jumlah</label><input v-model.number="editForm.quantity" class="input" type="number" min="1" /></div>
          <div class="form-group"><label class="form-label">Harga per unit</label><input v-model.number="editForm.price_per_unit" class="input" type="number" min="0" /></div>
          <div class="form-group"><label class="form-label">Referensi</label><input v-model="editForm.reference" class="input" /></div>
          <div class="form-group"><label class="form-label">Catatan</label><textarea v-model="editForm.note" class="input" /></div>
          <div v-if="editError" class="form-error" role="alert">{{ editError }}</div>
          <div class="flex justify-between" style="margin-top: 16px;"><button class="btn btn-ghost" @click="editingTx = null">Batal</button><button class="btn btn-primary" :disabled="saving" @click="saveEdit">{{ saving ? 'Menyimpan...' : 'Simpan' }}</button></div>
        </div>
      </div>
    </Teleport>
  </div>
</template>

<script setup lang="ts">
import type { Transaction } from '~/composables/useInventory'

const { getTransactions, getProducts, getTransactionLogs, updateTransaction, formatCurrency, formatDate } = useInventory()
const { canEditTransactions } = usePermissionSystem()

const loading = ref(true)
const transactions = ref<Transaction[]>([])
const products = ref<any[]>([])
const typeFilter = ref('')
const productFilter = ref('')
const logs = ref<any[]>([])
const editingTx = ref<Transaction | null>(null)
const saving = ref(false)
const editError = ref('')
const pageError = ref('')
const editForm = ref({ quantity: 1, price_per_unit: 0, reference: '', note: '' })

const filteredTransactions = computed(() => {
  let list = transactions.value
  if (typeFilter.value) list = list.filter(t => t.type === typeFilter.value)
  if (productFilter.value) list = list.filter(t => t.product_id === productFilter.value)
  return list
})

const totalIn = computed(() =>
  filteredTransactions.value.filter(t => t.type === 'in').reduce((s, t) => s + Number(t.total_price), 0)
)
const totalOut = computed(() =>
  filteredTransactions.value.filter(t => t.type === 'out').reduce((s, t) => s + Number(t.total_price), 0)
)

async function loadData() {
  loading.value = true
  pageError.value = ''
  try {
    const [txs, prods] = await Promise.all([getTransactions({ limit: 200 }), getProducts()])
    transactions.value = txs
    products.value = prods
    if (canEditTransactions()) await loadLogs()
  } catch (error: any) {
    pageError.value = error?.message || 'Data transaksi gagal dimuat.'
  } finally {
    loading.value = false
  }
}

async function loadLogs() {
  try {
    logs.value = await getTransactionLogs()
  } catch (error: any) {
    pageError.value = error?.message || 'Log perubahan transaksi gagal dimuat.'
  }
}

function openEdit(tx: Transaction) {
  editingTx.value = tx
  editError.value = ''
  editForm.value = { quantity: tx.quantity, price_per_unit: tx.price_per_unit, reference: tx.reference || '', note: tx.note || '' }
}

async function saveEdit() {
  if (!editingTx.value) return
  saving.value = true
  try {
    await updateTransaction(editingTx.value.id, editForm.value)
    editingTx.value = null
    await loadData()
  } catch (error: any) {
    editError.value = error?.message || 'Transaksi gagal diperbarui.'
  } finally { saving.value = false }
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
.transaction-card { padding: 16px; }
.transaction-card .table-wrap { border: 1px solid var(--border-color); border-radius: var(--radius-sm); }
.log-card { padding: 20px; }
.log-row { display: flex; align-items: center; gap: 12px; padding: 14px 16px; margin-top: 10px; border: 1px solid var(--border-color); border-radius: var(--radius-sm); background: var(--bg-700); flex-wrap: wrap; }
.log-actor { color: var(--text-secondary); font-size: 12px; }

.type-tabs {
  display: flex;
  background: var(--bg-800);
  border: 1px solid var(--border-color);
  border-radius: var(--radius-sm);
  padding: 4px;
  gap: 4px;
}
.type-tab {
  padding: 6px 16px;
  border-radius: 4px;
  border: none;
  background: transparent;
  color: var(--text-muted);
  font-size: 12px;
  font-weight: 500;
  cursor: pointer;
  transition: all var(--transition);
}
.type-tab:hover { color: var(--text-primary); }
.tab-active { background: var(--bg-600); color: var(--text-primary); }
.tab-in-active { background: rgba(0,255,136,0.1) !important; color: var(--neon-green) !important; }
.tab-out-active { background: rgba(255,34,68,0.1) !important; color: var(--neon-red) !important; }

.tx-summary {
  display: flex;
  align-items: center;
  gap: 16px;
  background: var(--bg-card);
  border: 1px solid var(--border-color);
  border-radius: var(--radius-sm);
  padding: 10px 16px;
}
.tx-summary-item { display: flex; flex-direction: column; gap: 2px; }
.tx-sum-label { font-size: 10px; color: var(--text-muted); text-transform: uppercase; letter-spacing: 0.05em; }
.tx-sum-value { font-family: var(--font-display); font-size: 13px; font-weight: 700; }
.tx-divider { width: 1px; height: 32px; background: var(--border-color); }

.ref-chip {
  font-family: var(--font-display);
  font-size: 10px;
  padding: 3px 8px;
  background: var(--bg-700);
  border: 1px solid var(--border-color);
  border-radius: 4px;
  color: var(--text-muted);
}

.tx-badge {
  display: inline-flex;
  align-items: center;
  padding: 4px 10px;
  border-radius: 100px;
  font-size: 11px;
  font-weight: 600;
}
.tx-badge-in { background: rgba(0,255,136,0.1); color: var(--neon-green); border: 1px solid rgba(0,255,136,0.3); }
.tx-badge-out { background: rgba(255,34,68,0.1); color: var(--neon-red); border: 1px solid rgba(255,34,68,0.3); }

.qty-in { color: var(--neon-green); }
.qty-out { color: var(--neon-red); }
.text-green { color: var(--neon-green); }
.text-red { color: var(--neon-red); }

.table-footer {
  padding: 12px 16px;
  border-top: 1px solid var(--border-color);
  font-size: 12px;
  color: var(--text-muted);
}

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

@media (max-width: 640px) {
  .transaction-card { padding: 10px; }
}
</style>
