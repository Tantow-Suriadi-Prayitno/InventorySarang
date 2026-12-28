import type { JwtPayload, User } from '@supabase/supabase-js'

export type RoleName = 'SuperAdmin' | 'Admin' | 'Staff'

export interface PermissionRule {
  key: string
  label: string
  description: string
  allowedRoles: RoleName[]
}

function normalizeRole(value: unknown): RoleName | null {
  if (typeof value !== 'string') return null

  const normalized = value.trim().toLowerCase()
  if (normalized.includes('super')) return 'SuperAdmin'
  if (normalized.includes('admin')) return 'Admin'
  if (normalized.includes('staff')) return 'Staff'
  return null
}

function getRoleFromUser(user: User | JwtPayload | null | undefined): RoleName | null {
  if (!user) return null

  // app_metadata is server-controlled. user_metadata can be changed by the user.
  const metadata = user.app_metadata ?? {}

  const possibleValues = [
    metadata.role,
    metadata.role_name,
    metadata.user_role,
    metadata.access_role,
    metadata.roles,
  ]

  for (const candidate of possibleValues) {
    const role = normalizeRole(candidate)
    if (role) return role
  }

  if (Array.isArray(metadata.roles)) {
    for (const candidate of metadata.roles) {
      const role = normalizeRole(candidate)
      if (role) return role
    }
  }

  return null
}

class PermissionSystem {
  private readonly storageKey = 'inventory-role-state'
  private readonly defaultRole: RoleName = 'Staff'

  constructor(private readonly roleState: Ref<RoleName>) {}

  getRoles(): RoleName[] {
    return ['SuperAdmin', 'Admin', 'Staff']
  }

  getCurrentRole(): RoleName {
    return this.roleState.value
  }

  getRoleLabel(role: RoleName) {
    return {
      SuperAdmin: 'Super Admin',
      Admin: 'Admin',
      Staff: 'Staff',
    }[role]
  }

  setCurrentRole(role: RoleName) {
    this.roleState.value = role
    if (typeof window !== 'undefined') {
      window.localStorage.setItem(this.storageKey, role)
    }
  }

  clearRole() {
    this.roleState.value = this.defaultRole
    if (typeof window !== 'undefined') {
      window.localStorage.removeItem(this.storageKey)
    }
  }

  getPermissionMatrix(): PermissionRule[] {
    return [
      {
        key: 'permissions.view',
        label: 'Lihat halaman izin',
        description: 'Akses ke halaman daftar permission dan matrix role.',
        allowedRoles: ['SuperAdmin'],
      },
      {
        key: 'permissions.manage',
        label: 'Edit permission',
        description: 'Mengubah akses role pada halaman permission.',
        allowedRoles: ['SuperAdmin'],
      },
      {
        key: 'dashboard.sales',
        label: 'Lihat monitoring penjualan',
        description: 'Mengakses dashboard monitoring sales dan ringkasan penjualan.',
        allowedRoles: ['SuperAdmin'],
      },
      {
        key: 'dashboard.items',
        label: 'Lihat dashboard item',
        description: 'Melihat ringkasan item, stok, dan informasi produk.',
        allowedRoles: ['SuperAdmin', 'Admin', 'Staff'],
      },
      {
        key: 'products.update',
        label: 'Update item',
        description: 'Mengubah data produk dan status item.',
        allowedRoles: ['SuperAdmin', 'Admin'],
      },
      {
        key: 'products.view',
        label: 'Lihat item',
        description: 'Melihat informasi produk dan daftar item.',
        allowedRoles: ['SuperAdmin', 'Admin', 'Staff'],
      },
      {
        key: 'categories.manage',
        label: 'Kelola kategori',
        description: 'Membuat, mengubah, dan menghapus kategori produk.',
        allowedRoles: ['SuperAdmin', 'Admin'],
      },
      {
        key: 'suppliers.manage',
        label: 'Kelola supplier',
        description: 'Melihat, membuat, mengubah, dan menghapus data supplier.',
        allowedRoles: ['SuperAdmin', 'Admin'],
      },
      {
        key: 'transactions.edit',
        label: 'Edit log transaksi',
        description: 'Mengubah keterangan dan detail transaksi stock masuk atau keluar.',
        allowedRoles: ['SuperAdmin', 'Admin'],
      },
    ]
  }

  canAccess(key: string) {
    const rule = this.getPermissionMatrix().find(item => item.key === key)
    return rule?.allowedRoles.includes(this.roleState.value) ?? false
  }

  canEditPermissions() {
    return this.canAccess('permissions.manage')
  }

  canViewSalesDashboard() {
    return this.canAccess('dashboard.sales')
  }

  canViewItemsDashboard() {
    return this.canAccess('dashboard.items')
  }

  canManageProducts() {
    return this.canAccess('products.update')
  }

  canManageCategories() {
    return this.canAccess('categories.manage')
  }

  canManageSuppliers() {
    return this.canAccess('suppliers.manage')
  }

  canViewProducts() {
    return this.canAccess('products.view')
  }

  canEditTransactions() {
    return this.canAccess('transactions.edit')
  }

  async updateUserRole(nextRole: RoleName) {
    const client = useSupabaseClient()
    const currentUser = useSupabaseUser().value
    const session = await client.auth.getSession()
    const accessToken = session.data.session?.access_token

    if (!currentUser?.id) {
      throw new Error('Tidak ada pengguna aktif untuk diperbarui role-nya.')
    }

    if (!accessToken) {
      throw new Error('Sesi login tidak valid. Silakan masuk kembali.')
    }

    const response = await $fetch<{ id: string; role: RoleName }>('/api/admin/users', {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${accessToken}`,
      },
      body: {
        userId: currentUser.id,
        role: nextRole,
      },
    })

    this.setCurrentRole(response.role)
    return response
  }

 initialize() {
  const user = useSupabaseUser()

  const syncFromAuth = () => {
    const authRole = getRoleFromUser(user.value)

    if (authRole) {
      // Role server-controlled ditemukan di app_metadata; cache hanya untuk UX.
      this.roleState.value = authRole
      if (typeof window !== 'undefined') {
        window.localStorage.setItem(this.storageKey, authRole)
      }
      return
    }

    // Tidak ada role di Supabase metadata -> JANGAN percaya localStorage sebagai sumber otorisasi.
    // Selalu jatuhkan ke role paling minim (least privilege), sambil bersihkan cache lama.
    this.clearRole()
  }

  syncFromAuth()
  watch(user, syncFromAuth, { immediate: true })
}
}

export function usePermissionSystem() {
  const role = useState<RoleName>('inventory-role', () => 'Staff')
  const system = new PermissionSystem(role)
  system.initialize()

  return {
    role,
    roles: system.getRoles(),
    getRoleLabel: system.getRoleLabel.bind(system),
    setCurrentRole: system.setCurrentRole.bind(system),
    clearRole: system.clearRole.bind(system),
    getCurrentRole: system.getCurrentRole.bind(system),
    getPermissionMatrix: system.getPermissionMatrix.bind(system),
    canAccess: system.canAccess.bind(system),
    canEditPermissions: system.canEditPermissions.bind(system),
    canViewSalesDashboard: system.canViewSalesDashboard.bind(system),
    canViewItemsDashboard: system.canViewItemsDashboard.bind(system),
    canManageProducts: system.canManageProducts.bind(system),
    canManageCategories: system.canManageCategories.bind(system),
    canManageSuppliers: system.canManageSuppliers.bind(system),
    canViewProducts: system.canViewProducts.bind(system),
    canEditTransactions: system.canEditTransactions.bind(system),
    updateUserRole: system.updateUserRole.bind(system),
  }
}
