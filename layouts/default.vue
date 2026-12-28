<template>
  <div class="app-shell">
    <!-- Sidebar -->
    <aside class="sidebar" :class="{ collapsed: sidebarCollapsed, 'mobile-open': mobileOpen }">
      <div class="sidebar-logo">
        <div class="logo-icon">
          <svg width="28" height="28" viewBox="0 0 28 28" fill="none">
            <path d="M4 20C4 20 8 10 14 10C20 10 24 20 24 20" stroke="#00ff88" stroke-width="2.5" stroke-linecap="round"/>
            <circle cx="14" cy="8" r="3" fill="#00ccff"/>
            <path d="M10 20L14 14L18 20" stroke="#00ccff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
          </svg>
        </div>
        <div v-if="!sidebarCollapsed || mobileOpen" class="logo-text">
          <span class="logo-main">SARANG</span>
          <span class="logo-sub">VAPERS</span>
        </div>
      </div>

      <nav class="sidebar-nav" @click="closeMobileNav">
        <NuxtLink to="/" class="nav-item" active-class="nav-active" exact>
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <rect x="3" y="3" width="7" height="7" rx="1"/>
            <rect x="14" y="3" width="7" height="7" rx="1"/>
            <rect x="3" y="14" width="7" height="7" rx="1"/>
            <rect x="14" y="14" width="7" height="7" rx="1"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Dashboard</span>
        </NuxtLink>

        <NuxtLink to="/products" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z"/>
            <polyline points="3.27 6.96 12 12.01 20.73 6.96"/>
            <line x1="12" y1="22.08" x2="12" y2="12"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Produk</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('categories.manage')" to="/categories" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <path d="M20 13V7a2 2 0 0 0-2-2h-6L4 13l7 7 9-7z" />
            <circle cx="15.5" cy="8.5" r="1" />
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Kategori</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('products.update')" to="/brands" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <path d="M20 13V7a2 2 0 0 0-2-2h-6L4 13l7 7 9-7z" />
            <circle cx="15.5" cy="8.5" r="1" />
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Brand</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('products.view')" to="/skus" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <path d="M4 4h16v16H4z" /><path d="M8 8h8M8 12h8M8 16h4" />
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">SKU &amp; Web</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('products.update')" to="/variants" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <path d="M4 7h16M4 12h16M4 17h16" /><circle cx="8" cy="7" r="2" fill="var(--bg-800)" /><circle cx="15" cy="12" r="2" fill="var(--bg-800)" /><circle cx="10" cy="17" r="2" fill="var(--bg-800)" />
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Varian Produk</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('products.update')" to="/bundles" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <path d="m12 3 9 5-9 5-9-5 9-5z" /><path d="m3 12 9 5 9-5M3 16l9 5 9-5" />
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Bundling</span>
        </NuxtLink>

        <NuxtLink to="/transactions" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <polyline points="23 6 13.5 15.5 8.5 10.5 1 18"/>
            <polyline points="17 6 23 6 23 12"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Transaksi</span>
        </NuxtLink>

        <NuxtLink to="/stock-in" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M12 5v14M5 12l7 7 7-7"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Stok Masuk</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('suppliers.manage')" to="/suppliers" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <circle cx="9" cy="8" r="4"/>
            <path d="M3 21v-2a6 6 0 0 1 12 0v2"/>
            <path d="M16 11a4 4 0 0 1 0 7"/>
            <path d="M21 21v-2a6 6 0 0 0-3-5.2"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Supplier</span>
        </NuxtLink>

        <NuxtLink to="/due-invoices" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
            <rect x="3" y="4" width="18" height="17" rx="2" /><path d="M16 2v4M8 2v4M3 10h18M8 14h3" />
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Jatuh Tempo</span>
        </NuxtLink>

        <NuxtLink to="/stock-out" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M12 19V5M5 12l7-7 7 7"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Stok Keluar</span>
        </NuxtLink>
        <NuxtLink to="/warehouse-qr" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <rect x="3" y="3" width="7" height="7" rx="1"/>
            <rect x="14" y="3" width="7" height="7" rx="1"/>
            <rect x="3" y="14" width="7" height="7" rx="1"/>
            <rect x="14" y="14" width="7" height="7" rx="1"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">QR Warehouse</span>
        </NuxtLink>

        <NuxtLink v-if="canAccess('permissions.view')" to="/permissions" class="nav-item" active-class="nav-active">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M12 3l7 4v5c0 5-3.5 8-7 9-3.5-1-7-4-7-9V7l7-4z"/>
            <path d="M9 12l2 2 4-4"/>
          </svg>
          <span v-if="!sidebarCollapsed || mobileOpen">Permission</span>
        </NuxtLink>
      </nav>

      <button class="sidebar-toggle" @click="sidebarCollapsed = !sidebarCollapsed">
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <polyline v-if="!sidebarCollapsed" points="15 18 9 12 15 6"/>
          <polyline v-else points="9 18 15 12 9 6"/>
        </svg>
      </button>
    </aside>
    <button v-if="mobileOpen" class="mobile-backdrop" aria-label="Tutup menu navigasi" @click="closeMobileNav"></button>

    <!-- Main content -->
    <div class="main-area">
      <!-- Top bar -->
      <header class="topbar">
        <div class="topbar-left">
          <button class="mobile-menu-toggle" aria-label="Buka menu navigasi" :aria-expanded="mobileOpen" @click="mobileOpen = !mobileOpen">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true">
              <path d="M4 6h16M4 12h16M4 18h16" />
            </svg>
          </button>
          <h1 class="page-title">{{ pageTitle }}</h1>
        </div>
        <div class="topbar-right">
          <div class="time-display">
            <span class="font-display" style="font-size:12px; color: var(--neon-cyan);">{{ currentTime }}</span>
            <span style="font-size:11px; color: var(--text-muted);">{{ currentDate }}</span>
          </div>
          <div class="topbar-badge">
            <span class="dot dot-green"></span>
            <span style="font-size:12px; color: var(--text-secondary);">{{ getRoleLabel(getCurrentRole()) }}</span>
          </div>
          <button class="btn btn-ghost btn-sm" @click="logout">Logout</button>
        </div>
      </header>

      <main class="main-content">
        <slot />
      </main>
    </div>
  </div>
</template>

<script setup lang="ts">
import { useRoute } from 'vue-router'

const sidebarCollapsed = ref(false)
const mobileOpen = ref(false)
const route = useRoute()
const router = useRouter()
const supabase = useSupabaseClient()
const { getCurrentRole, getRoleLabel, canAccess, clearRole } = usePermissionSystem()

const pageTitles: Record<string, string> = {
  '/': 'Dashboard Overview',
  '/products': 'Manajemen Produk',
  '/categories': 'Manajemen Kategori',
  '/brands': 'Manajemen Brand',
  '/skus': 'SKU & Katalog Online',
  '/variants': 'Varian Produk',
  '/bundles': 'Bundling Produk',
  '/transactions': 'Riwayat Transaksi',
  '/stock-in': 'Pembelian & Stok Masuk',
  '/due-invoices': 'Jatuh Tempo Pembelian',
  '/suppliers': 'Manajemen Supplier',
  '/stock-out': 'Stok Keluar',
  '/warehouse-qr': 'QR Warehouse',
  '/permissions': 'Permission & Role',
}

const pageTitle = computed(() => pageTitles[route.path] || 'Sarang Vapers')

function closeMobileNav() {
  mobileOpen.value = false
}

const now = useNow()
const currentTime = computed(() => now.value.toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit', second: '2-digit' }))
const currentDate = computed(() => now.value.toLocaleDateString('id-ID', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' }))

async function logout() {
  try {
    await supabase.auth.signOut({ scope: 'global' })
  } finally {
    clearRole()
    await router.replace('/login')
  }
}
</script>

<style scoped>
.app-shell {
  display: flex;
  min-height: 100vh;
}

.sidebar {
  width: 220px;
  background: var(--bg-800);
  border-right: 1px solid var(--border-color);
  display: flex;
  flex-direction: column;
  position: fixed;
  left: 0;
  top: 0;
  bottom: 0;
  z-index: 100;
  transition: width 0.3s ease;
}
.sidebar.collapsed { width: 64px; }

.sidebar-logo {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 20px 16px;
  border-bottom: 1px solid var(--border-color);
}
.logo-icon {
  width: 40px;
  height: 40px;
  background: linear-gradient(135deg, rgba(0,255,136,0.15), rgba(0,204,255,0.15));
  border: 1px solid rgba(0,204,255,0.3);
  border-radius: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}
.logo-text {
  display: flex;
  flex-direction: column;
  line-height: 1.1;
}
.logo-main {
  font-family: var(--font-display);
  font-size: 14px;
  font-weight: 900;
  color: var(--neon-cyan);
  letter-spacing: 0.15em;
  text-shadow: 0 0 10px rgba(0,204,255,0.5);
}
.logo-sub {
  font-family: var(--font-display);
  font-size: 10px;
  font-weight: 400;
  color: var(--neon-green);
  letter-spacing: 0.25em;
}

.sidebar-nav {
  flex: 1;
  padding: 16px 8px;
  display: flex;
  flex-direction: column;
  gap: 4px;
  overflow-y: auto;
}

.nav-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
  border-radius: var(--radius-sm);
  color: var(--text-secondary);
  text-decoration: none;
  font-size: 13px;
  font-weight: 500;
  transition: all var(--transition);
  white-space: nowrap;
  overflow: hidden;
}
.nav-item:hover {
  background: rgba(0,204,255,0.08);
  color: var(--neon-cyan);
}
.nav-active {
  background: rgba(0,204,255,0.12) !important;
  color: var(--neon-cyan) !important;
  border-left: 2px solid var(--neon-cyan);
}

.sidebar-toggle {
  margin: 16px 8px;
  padding: 10px;
  background: var(--bg-700);
  border: 1px solid var(--border-color);
  border-radius: var(--radius-sm);
  color: var(--text-muted);
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all var(--transition);
}
.sidebar-toggle:hover {
  border-color: var(--neon-cyan);
  color: var(--neon-cyan);
}

.main-area {
  flex: 1;
  margin-left: 220px;
  min-height: 100vh;
  display: flex;
  flex-direction: column;
  transition: margin-left 0.3s ease;
}
.sidebar.collapsed ~ .main-area { margin-left: 64px; }

.topbar {
  height: 64px;
  background: var(--bg-800);
  border-bottom: 1px solid var(--border-color);
  padding: 0 24px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  position: sticky;
  top: 0;
  z-index: 50;
}
.topbar-left {
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
}
.mobile-menu-toggle {
  display: none;
  width: 38px;
  height: 38px;
  align-items: center;
  justify-content: center;
  flex: 0 0 auto;
  background: var(--bg-700);
  border: 1px solid var(--border-color);
  border-radius: var(--radius-sm);
  color: var(--text-primary);
  cursor: pointer;
}
.mobile-menu-toggle:hover {
  border-color: var(--neon-cyan);
  color: var(--neon-cyan);
}
.mobile-backdrop { display: none; }
.page-title {
  font-family: var(--font-display);
  font-size: 15px;
  font-weight: 700;
  color: var(--text-primary);
  letter-spacing: 0.08em;
  text-transform: uppercase;
}
.topbar-right {
  display: flex;
  align-items: center;
  gap: 20px;
}
.time-display {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 1px;
}
.topbar-badge {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 6px 12px;
  background: rgba(0,255,136,0.05);
  border: 1px solid rgba(0,255,136,0.2);
  border-radius: 100px;
}

.main-content {
  flex: 1;
  padding: 24px;
  max-width: 1400px;
  width: 100%;
}

@media (max-width: 768px) {
  .sidebar {
    width: 260px;
    max-width: calc(100vw - 56px);
    transform: translateX(-100%);
    transition: transform 0.25s ease;
    box-shadow: 12px 0 32px rgba(0, 0, 0, 0.25);
  }
  .sidebar.collapsed { width: 260px; }
  .sidebar.mobile-open { transform: translateX(0); }
  .sidebar.mobile-open .logo-text,
  .sidebar.mobile-open .nav-item span { display: flex; }
  .sidebar-toggle { display: none; }
  .main-area,
  .sidebar.collapsed ~ .main-area { margin-left: 0; }
  .mobile-menu-toggle { display: inline-flex; }
  .mobile-backdrop {
    display: block;
    position: fixed;
    inset: 0;
    z-index: 90;
    border: 0;
    background: rgba(0, 0, 0, 0.58);
    backdrop-filter: blur(2px);
  }
  .topbar { padding: 0 16px; gap: 12px; }
  .topbar-right { gap: 10px; }
  .topbar-right .time-display { display: none; }
  .topbar-badge { padding: 5px 8px; }
  .main-content { padding: 18px 16px; }
  .page-title { font-size: 13px; letter-spacing: 0.04em; }
}
@media (max-width: 420px) {
  .topbar { padding: 0 12px; }
  .topbar-badge { display: none; }
  .main-content { padding: 14px 12px; }
}
</style>
