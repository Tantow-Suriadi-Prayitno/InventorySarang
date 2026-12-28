<template>
  <div class="animate-slide-up">
    <div class="page-heading">
      <div>
        <h2 class="section-title">Jatuh Tempo Pembelian</h2>
        <p class="muted">Pantau invoice stok masuk yang sudah diposting dan belum dibayar.</p>
      </div>
      <NuxtLink to="/stock-in" class="btn btn-ghost btn-sm">Lihat Pembelian</NuxtLink>
    </div>

    <div v-if="errorMessage" class="form-error" role="alert">{{ errorMessage }}</div>
    <section class="summary-row">
      <div class="card summary-card"><span>Belum lunas</span><strong>{{ invoices.length }}</strong></div>
      <div class="card summary-card"><span>Total tagihan</span><strong>{{ formatCurrency(totalDue) }}</strong></div>
      <div class="card summary-card"><span>Lewat jatuh tempo</span><strong class="overdue-total">{{ overdueInvoices.length }}</strong></div>
    </section>

    <div class="card" style="padding: 0; overflow: hidden;">
      <div class="table-wrap">
        <table>
          <thead><tr><th>Supplier</th><th>No. Invoice</th><th>Jatuh Tempo</th><th>Status</th><th style="text-align:right">Total Tagihan</th><th>Aksi</th></tr></thead>
          <tbody>
            <tr v-if="loading"><td colspan="6" class="empty-cell">Memuat invoice...</td></tr>
            <tr v-else-if="invoices.length === 0"><td colspan="6" class="empty-cell">Tidak ada invoice yang belum dibayar.</td></tr>
            <tr v-for="invoice in invoices" :key="invoice.id">
              <td class="supplier-name">{{ invoice.suppliers?.name || 'Supplier' }}</td>
              <td>{{ invoice.reference || '—' }}</td>
              <td>
                <span :class="isOverdue(invoice.due_date) ? 'overdue-label' : 'date-label'">{{ formatDueDate(invoice.due_date) }}</span>
              </td>
              <td><span :class="isOverdue(invoice.due_date) ? 'badge badge-red' : 'badge badge-yellow'">{{ isOverdue(invoice.due_date) ? 'Terlambat' : 'Belum dibayar' }}</span></td>
              <td class="amount">{{ formatCurrency(invoice.total_amount) }}</td>
              <td><button class="btn btn-success btn-sm" :disabled="savingId === invoice.id" @click="markPaid(invoice)">{{ savingId === invoice.id ? 'Menyimpan...' : 'Tandai Dibayar' }}</button></td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import type { PurchaseInvoice } from '~/composables/useInventory'

const { getPurchaseInvoices, updatePurchasePaymentStatus, formatCurrency } = useInventory()
const invoices = ref<PurchaseInvoice[]>([])
const loading = ref(true)
const savingId = ref('')
const errorMessage = ref('')
const today = new Date().toISOString().slice(0, 10)
const totalDue = computed(() => invoices.value.reduce((sum, invoice) => sum + Number(invoice.total_amount), 0))
const overdueInvoices = computed(() => invoices.value.filter(invoice => invoice.due_date && invoice.due_date < today))

function isOverdue(dueDate: string | null) {
  return Boolean(dueDate && dueDate < today)
}

function formatDueDate(dueDate: string | null) {
  if (!dueDate) return '—'
  return new Date(`${dueDate}T00:00:00`).toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric' })
}

async function loadInvoices() {
  loading.value = true
  errorMessage.value = ''
  try {
    const allInvoices = await getPurchaseInvoices()
    invoices.value = allInvoices
      .filter(invoice => invoice.payment_status === 'unpaid' && invoice.report_status === 'posted' && invoice.due_date)
      .sort((a, b) => (a.due_date || '').localeCompare(b.due_date || ''))
  } catch (error: any) {
    errorMessage.value = error?.message || 'Invoice jatuh tempo gagal dimuat.'
  } finally {
    loading.value = false
  }
}

async function markPaid(invoice: PurchaseInvoice) {
  savingId.value = invoice.id
  errorMessage.value = ''
  try {
    await updatePurchasePaymentStatus(invoice.id, 'paid')
    invoices.value = invoices.value.filter(row => row.id !== invoice.id)
  } catch (error: any) {
    errorMessage.value = error?.message || 'Status pembayaran gagal diperbarui.'
  } finally {
    savingId.value = ''
  }
}

onMounted(loadInvoices)
</script>

<style scoped>
.page-heading { display: flex; align-items: flex-start; justify-content: space-between; gap: 16px; flex-wrap: wrap; margin-bottom: 18px; }
.section-title { margin: 0 0 6px; color: var(--text-primary); font-family: var(--font-display); font-size: 14px; letter-spacing: .08em; text-transform: uppercase; }
.muted, .empty-cell { color: var(--text-muted); font-size: 12px; }
.summary-row { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px; margin-bottom: 18px; }
.summary-card { display: grid; gap: 8px; color: var(--text-muted); font-size: 11px; }
.summary-card strong { color: var(--text-primary); font-family: var(--font-display); font-size: 18px; }
.overdue-total, .overdue-label { color: var(--neon-red) !important; }
.supplier-name { color: var(--text-primary); font-weight: 600; }
.amount { text-align: right; color: var(--neon-yellow); font-weight: 700; white-space: nowrap; }
.date-label { color: var(--text-secondary); }
.badge { display: inline-block; padding: 4px 8px; border: 1px solid currentColor; border-radius: 99px; font-size: 10px; white-space: nowrap; }
.badge-red { color: var(--neon-red); }
.badge-yellow { color: var(--neon-yellow); }
.empty-cell { padding: 42px; text-align: center; }
.form-error { padding: 10px 12px; margin-bottom: 14px; border: 1px solid rgba(255,95,95,.35); border-radius: 8px; color: #ff8f8f; font-size: 13px; }
@media (max-width: 640px) { .summary-row { grid-template-columns: 1fr; } }
</style>
