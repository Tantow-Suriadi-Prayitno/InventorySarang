<template>
  <div class="dashboard animate-slide-up">
    <RoleGate :allowed="canViewSalesDashboard() || canViewItemsDashboard()">
    <div class="dashboard-filters card">
      <select v-model="categoryFilter" class="input"><option value="">Semua kategori</option><option v-for="category in dashboardCategories" :key="category" :value="category">{{ category }}</option></select>
      <select v-model="stockFilter" class="input"><option value="">Semua status stok</option><option value="low">Stok rendah</option><option value="safe">Stok aman</option></select>
      <select v-model="movementFilter" class="input"><option value="">Semua pergerakan</option><option value="in">Stok masuk</option><option value="out">Stok keluar</option></select>
      <button class="btn btn-ghost btn-sm" @click="resetFilters">Reset</button>
    </div>
<div v-if="canViewSalesDashboard()" class="card" style="margin-bottom: 20px; padding: 14px 16px;">
      <div class="flex items-center justify-between">
        <div>
          <div class="section-title">Mode akses</div>
          <div class="muted">Role aktif: {{ getRoleLabel(getCurrentRole()) }}</div>
        </div>
        <button class="btn btn-ghost btn-sm" :disabled="loading" @click="loadData">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" :class="{ 'spin': loading }">
            <polyline points="23 4 23 10 17 10"/>
            <path d="M20.49 15a9 9 0 1 1-2.12-9.36L23 10"/>
          </svg>
          {{ loading ? 'Memuat...' : 'Refresh' }}
        </button>
      </div>
    </div>

    <!-- Stats row -->
    <div v-if="canViewItemsDashboard()" class="grid-4" style="margin-bottom: 24px;">
      <StatCard
        v-for="stat in stats"
        :key="stat.key"
        :label="stat.label"
        :value="stat.value"
        :sub="stat.sub"
        :color="stat.color"
        :icon="stat.icon"
        :loading="loading"
      />
    </div>

    <!-- Charts row -->
    <div v-if="canViewSalesDashboard()" class="grid-2" style="margin-bottom: 24px;">
      <!-- Stock movement chart -->
      <div class="card">
        <div class="flex items-center justify-between" style="margin-bottom: 20px;">
          <h3 class="chart-title">Pergerakan Stok 30 Hari</h3>
          <div class="flex gap-2">
            <span class="badge badge-green">Masuk</span>
            <span class="badge badge-red">Keluar</span>
          </div>
        </div>
        <div style="height: 240px; position: relative;">
          <ClientOnly>
            <LineChart v-if="chartData" :data="chartData" :options="lineOptions" />
          </ClientOnly>
        </div>
      </div>

      <!-- Category distribution -->
      <div class="card">
        <div class="flex items-center justify-between" style="margin-bottom: 20px;">
          <h3 class="chart-title">Distribusi Kategori</h3>
        </div>
        <div style="height: 240px; position: relative; display: flex; align-items: center; justify-content: center;">
          <ClientOnly>
            <DoughnutChart v-if="categoryChartData" :data="categoryChartData" :options="doughnutOptions" style="max-height: 220px;" />
          </ClientOnly>
        </div>
      </div>
    </div>

    <!-- Low stock + recent transactions -->
    <div v-if="canViewItemsDashboard()" class="grid-2">
      <!-- Low Stock Alert -->
      <div class="card">
        <div class="flex items-center justify-between" style="margin-bottom: 16px;">
          <h3 class="chart-title">
            <span style="color: var(--neon-red);">Alert</span> Stok Rendah
          </h3>
          <span class="badge badge-red">{{ lowStockProducts.length }} item</span>
        </div>
        <div v-if="loading" class="skeleton-list">
          <div v-for="i in 4" :key="i" class="skeleton-row"></div>
        </div>
        <div v-else-if="lowStockProducts.length === 0" class="empty-state">
          <span style="color: var(--neon-green); font-size: 32px;">✓</span>
          <p>Semua stok dalam kondisi aman</p>
        </div>
        <div v-else class="low-stock-list">
          <div v-for="p in lowStockProducts" :key="p.id" class="low-stock-item">
            <div class="low-stock-info">
              <span class="low-stock-name">{{ p.name }}</span>
              <span class="low-stock-sku">{{ p.sku }}</span>
            </div>
            <div class="low-stock-right">
              <span class="stock-num" :class="p.stock === 0 ? 'text-red' : 'text-yellow'">
                {{ p.stock }} {{ p.unit }}
              </span>
              <span style="font-size: 10px; color: var(--text-muted);">min: {{ p.min_stock }}</span>
            </div>
          </div>
        </div>
      </div>

      <!-- Recent transactions -->
      <div class="card">
        <div class="flex items-center justify-between" style="margin-bottom: 16px;">
          <h3 class="chart-title">Transaksi Terbaru</h3>
          <NuxtLink to="/transactions" class="btn btn-ghost btn-sm">Lihat Semua</NuxtLink>
        </div>
        <div v-if="loading" class="skeleton-list">
          <div v-for="i in 5" :key="i" class="skeleton-row"></div>
        </div>
        <div v-else class="recent-tx-list">
          <div v-for="tx in recentTransactions" :key="tx.id" class="recent-tx-item">
            <div class="tx-type-badge" :class="tx.type === 'in' ? 'tx-in' : 'tx-out'">
              {{ tx.type === 'in' ? '▲' : '▼' }}
            </div>
            <div class="tx-info">
              <span class="tx-name">{{ tx.products?.name }}</span>
              <span class="tx-date">{{ formatDate(tx.created_at) }}</span>
            </div>
            <div class="tx-qty" :class="tx.type === 'in' ? 'text-green' : 'text-red'">
              {{ tx.type === 'in' ? '+' : '-' }}{{ tx.quantity }} {{ tx.products?.unit }}
            </div>
          </div>
        </div>
      </div>
    </div>
    </RoleGate>
  </div>
</template>

<script setup lang="ts">
import type { DashboardStats, DashboardTransaction } from '~/composables/useInventory'
import { Line as LineChart, Doughnut as DoughnutChart } from 'vue-chartjs'
import {
  Chart as ChartJS,
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  ArcElement,
  Tooltip,
  Legend,
  Filler,
} from 'chart.js'

ChartJS.register(CategoryScale, LinearScale, PointElement, LineElement, ArcElement, Tooltip, Legend, Filler)

const { getDashboardStats, getProducts, getTransactions, formatDate, formatCurrency } = useInventory()
const { getCurrentRole, getRoleLabel, canViewSalesDashboard, canViewItemsDashboard } = usePermissionSystem()

const loading = ref(true)
const dashboardData = ref<DashboardStats | null>(null)
const lowStockProducts = ref<any[]>([])
const recentTransactions = ref<any[]>([])
const allDashboardProducts = ref<any[]>([])
const categoryFilter = ref('')
const stockFilter = ref('')
const movementFilter = ref('')
const dashboardCategories = computed(() => [...new Set(allDashboardProducts.value.map(product => product.categories?.name).filter(Boolean))] as string[])

const stats = computed(() => {
  if (!dashboardData.value) return Array(4).fill({ label: '', value: '-', sub: '', color: 'cyan', icon: '' })
  const d = dashboardData.value
  return [
    {
      key: 'products',
      label: 'Total Produk Aktif',
      value: d.totalProducts.toString(),
      sub: `${d.lowStockCount} butuh restock`,
      color: 'cyan',
      icon: 'box',
    },
    {
      key: 'value',
      label: 'Nilai Inventori',
      value: formatCurrency(d.totalInventoryValue),
      sub: 'Total nilai stok',
      color: 'green',
      icon: 'money',
    },
    {
      key: 'in',
      label: 'Stok Masuk (30 hr)',
      value: d.stockInCount.toString(),
      sub: formatCurrency(d.revenueIn),
      color: 'orange',
      icon: 'arrow-down',
    },
    {
      key: 'out',
      label: 'Stok Keluar (30 hr)',
      value: d.stockOutCount.toString(),
      sub: formatCurrency(d.revenueOut),
      color: 'pink',
      icon: 'arrow-up',
    },
  ]
})

const chartData = computed(() => {
  if (!dashboardData.value) return null
  const txs: DashboardTransaction[] = dashboardData.value.transactions

  const days: Record<string, { in: number; out: number }> = {}
  for (let i = 29; i >= 0; i--) {
    const d = new Date()
    d.setDate(d.getDate() - i)
    const key = d.toLocaleDateString('id-ID', { day: '2-digit', month: 'short' })
    days[key] = { in: 0, out: 0 }
  }
  txs.forEach(t => {
    const key = new Date(t.created_at).toLocaleDateString('id-ID', { day: '2-digit', month: 'short' })
    if (days[key]) {
      if (t.type === 'in') days[key].in += t.quantity
      else days[key].out += t.quantity
    }
  })

  const labels = Object.keys(days).filter((_, i) => i % 3 === 0)
  const inData = Object.entries(days).filter((_, i) => i % 3 === 0).map(([, v]) => v.in)
  const outData = Object.entries(days).filter((_, i) => i % 3 === 0).map(([, v]) => v.out)

  return {
    labels,
    datasets: [
      {
        label: 'Masuk',
        data: inData,
        borderColor: '#00ff88',
        backgroundColor: 'rgba(0,255,136,0.1)',
        borderWidth: 2,
        pointRadius: 4,
        pointBackgroundColor: '#00ff88',
        tension: 0.4,
        fill: true,
      },
      {
        label: 'Keluar',
        data: outData,
        borderColor: '#ff2244',
        backgroundColor: 'rgba(255,34,68,0.1)',
        borderWidth: 2,
        pointRadius: 4,
        pointBackgroundColor: '#ff2244',
        tension: 0.4,
        fill: true,
      },
    ],
  }
})

const categoryChartData = computed(() => {
  const grouped = allDashboardProducts.value.reduce<Record<string, number>>((result, product) => {
    const category = product.categories?.name || 'Tanpa kategori'
    if (!categoryFilter.value || category === categoryFilter.value) result[category] = (result[category] || 0) + Number(product.stock)
    return result
  }, {})
  if (!Object.keys(grouped).length) return null
  return {
    labels: Object.keys(grouped),
    datasets: [{
      data: Object.values(grouped),
      backgroundColor: [
        'rgba(0,255,136,0.8)',
        'rgba(0,204,255,0.8)',
        'rgba(255,107,53,0.8)',
        'rgba(255,204,0,0.8)',
        'rgba(255,0,153,0.8)',
      ],
      borderColor: ['#00ff88', '#00ccff', '#ff6b35', '#ffcc00', '#ff0099'],
      borderWidth: 2,
    }],
  }
})

const lineOptions = {
  responsive: true,
  maintainAspectRatio: false,
  plugins: { legend: { display: false } },
  scales: {
    x: {
      ticks: { color: '#4a6080', font: { size: 10 } },
      grid: { color: 'rgba(0,204,255,0.06)' },
      border: { color: 'rgba(0,204,255,0.1)' },
    },
    y: {
      ticks: { color: '#4a6080', font: { size: 10 } },
      grid: { color: 'rgba(0,204,255,0.06)' },
      border: { color: 'rgba(0,204,255,0.1)' },
    },
  },
}

const doughnutOptions = {
  responsive: true,
  maintainAspectRatio: true,
  plugins: {
    legend: {
      position: 'right' as const,
      labels: { color: '#8ba3c7', font: { size: 11 }, padding: 12, boxWidth: 12 },
    },
  },
}

async function loadData() {
  loading.value = true
  try {
    const [stats, products, txs] = await Promise.all([
      getDashboardStats(),
      getProducts(),
      getTransactions({ limit: 8 }),
    ])
    dashboardData.value = stats
    allDashboardProducts.value = products
    applyFilters(products, txs)
  } finally {
    loading.value = false
  }
}

function applyFilters(products: any[], txs: any[]) {
  const visible = products.filter(product => {
    const categoryMatch = !categoryFilter.value || product.categories?.name === categoryFilter.value
    const stockMatch = !stockFilter.value || (stockFilter.value === 'low' ? product.stock <= product.min_stock : product.stock > product.min_stock)
    return product.is_active && categoryMatch && stockMatch
  })
  lowStockProducts.value = visible.filter(product => product.stock <= product.min_stock)
  recentTransactions.value = txs.filter(tx => {
    const product = products.find(item => item.id === tx.product_id)
    return (!categoryFilter.value || product?.categories?.name === categoryFilter.value) && (!movementFilter.value || tx.type === movementFilter.value)
  })
}

watch([categoryFilter, stockFilter, movementFilter], () => applyFilters(allDashboardProducts.value, dashboardData.value?.transactions || []))
function resetFilters() { categoryFilter.value = ''; stockFilter.value = ''; movementFilter.value = '' }

// Refresh data setiap kali halaman diaktifkan kembali (navigasi balik / keep-alive)
onActivated(() => {
  loadData()
})

// Auto-refresh saat window kembali fokus (misal setelah berpindah tab)
function handleFocus() {
  loadData()
}
onMounted(() => {
  loadData()
  window.addEventListener('focus', handleFocus)
})
onBeforeUnmount(() => {
  window.removeEventListener('focus', handleFocus)
})
</script>

<style scoped>
.dashboard { animation: slide-up 0.4s ease; }
.dashboard-filters { display: flex; gap: 10px; align-items: center; margin-bottom: 20px; flex-wrap: wrap; }
.dashboard-filters .input { width: auto; min-width: 170px; }

.spin { animation: spin 1s linear infinite; }
@keyframes spin { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }

.chart-title {
  font-family: var(--font-display);
  font-size: 12px;
  font-weight: 700;
  color: var(--text-primary);
  text-transform: uppercase;
  letter-spacing: 0.08em;
}

.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 32px;
  color: var(--text-muted);
  font-size: 13px;
}

.low-stock-list { display: flex; flex-direction: column; gap: 8px; }
.low-stock-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 10px 12px;
  background: var(--bg-700);
  border-radius: var(--radius-sm);
  border: 1px solid rgba(255,34,68,0.15);
}
.low-stock-info { display: flex; flex-direction: column; gap: 2px; }
.low-stock-name { font-size: 13px; color: var(--text-primary); }
.low-stock-sku { font-size: 11px; color: var(--text-muted); }
.low-stock-right { display: flex; flex-direction: column; align-items: flex-end; gap: 2px; }
.stock-num { font-family: var(--font-display); font-size: 14px; font-weight: 700; }
.text-red { color: var(--neon-red); }
.text-yellow { color: var(--neon-yellow); }
.text-green { color: var(--neon-green); }

.recent-tx-list { display: flex; flex-direction: column; gap: 6px; }
.recent-tx-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 8px 12px;
  background: var(--bg-700);
  border-radius: var(--radius-sm);
}
.tx-type-badge {
  width: 30px;
  height: 30px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 11px;
  font-weight: 700;
  flex-shrink: 0;
}
.tx-in { background: rgba(0,255,136,0.15); color: var(--neon-green); border: 1px solid rgba(0,255,136,0.3); }
.tx-out { background: rgba(255,34,68,0.15); color: var(--neon-red); border: 1px solid rgba(255,34,68,0.3); }
.tx-info { flex: 1; display: flex; flex-direction: column; gap: 2px; min-width: 0; }
.tx-name { font-size: 12px; color: var(--text-primary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.tx-date { font-size: 10px; color: var(--text-muted); }
.tx-qty { font-family: var(--font-display); font-size: 13px; font-weight: 700; flex-shrink: 0; }

.skeleton-list { display: flex; flex-direction: column; gap: 8px; }
.skeleton-row {
  height: 44px;
  background: linear-gradient(90deg, var(--bg-700) 25%, var(--bg-600) 50%, var(--bg-700) 75%);
  background-size: 200% 100%;
  border-radius: var(--radius-sm);
  animation: shimmer 1.5s infinite;
}
@keyframes shimmer {
  0% { background-position: 200% 0; }
  100% { background-position: -200% 0; }
}
</style>
