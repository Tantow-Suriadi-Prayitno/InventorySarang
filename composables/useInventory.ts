export interface Category {
  id: string
  name: string
  color: string
  created_at: string
}

export interface Product {
  id: string
  name: string
  sku: string
  category_id: string | null
  description: string
  price: number
  cost_price: number
  stock: number
  min_stock: number
  unit: string
  brand: string
  brand_id?: string | null
  variant_name?: string
  variant_attributes?: Record<string, string>
  store_visible?: boolean
  image_url: string
  is_active: boolean
  created_at: string
  updated_at: string
  categories?: Category
  brands?: Brand
}

export interface Transaction {
  id: string
  product_id: string
  type: 'in' | 'out'
  quantity: number
  price_per_unit: number
  total_price: number
  note: string
  reference: string
  purchase_invoice_item_id?: string | null
  created_at: string
  updated_at?: string
  products?: Product
}

export interface TransactionLog {
  id: string
  transaction_id: string
  action: 'created' | 'updated'
  changed_by: string | null
  changed_by_email?: string | null
  old_data: Record<string, unknown> | null
  new_data: Record<string, unknown> | null
  created_at: string
}

export interface Supplier {
  id: string
  name: string
  phone: string
  address: string
  created_at: string
}

export interface Brand {
  id: string
  name: string
  created_at: string
}

export interface BundleItem {
  id: string
  product_id: string
  quantity: number
  products?: Pick<Product, 'id' | 'name' | 'sku' | 'cost_price' | 'stock' | 'unit'>
}

export interface Bundle {
  id: string
  name: string
  sku: string
  description: string
  margin_type: 'percent' | 'nominal'
  margin_value: number
  cost_total: number
  sale_price: number
  is_active: boolean
  store_visible: boolean
  created_at: string
  bundle_items?: BundleItem[]
}

export interface PurchaseInvoiceItem {
  id: string
  product_id: string
  quantity: number
  price_per_unit: number
  line_total: number
  products?: Pick<Product, 'id' | 'name' | 'sku' | 'unit'>
}

export interface PurchaseInvoice {
  id: string
  supplier_id: string
  reference: string
  status: 'pending' | 'success'
  report_status: 'draft' | 'posted'
  payment_status: 'unpaid' | 'paid'
  tax_type: 'percent' | 'nominal'
  tax_value: number
  subtotal: number
  tax_amount: number
  total_amount: number
  due_date: string | null
  note: string
  stock_applied: boolean
  created_at: string
  suppliers?: Supplier
  purchase_invoice_items?: PurchaseInvoiceItem[]
}

export interface DashboardTransaction {
  product_id: string
  type: 'in' | 'out'
  quantity: number
  total_price: number
  created_at: string
}

export interface DashboardStats {
  totalProducts: number
  lowStockCount: number
  totalInventoryValue: number
  stockInCount: number
  stockOutCount: number
  revenueIn: number
  revenueOut: number
  transactions: DashboardTransaction[]
}

export function useInventory() {
  const supabase = useSupabaseClient()

  async function getCategories() {
    const { data, error } = await supabase.from('categories').select('*').order('name')
    if (error) throw error
    return data as Category[]
  }

  async function createCategory(category: { name: string; color: string }) {
    const { data, error } = await (supabase.from('categories') as any)
      .insert({ name: category.name, color: category.color })
      .select('*')
      .single()
    if (error) throw error
    return data as Category
  }

  async function updateCategory(id: string, category: { name: string; color: string }) {
    const { data, error } = await (supabase.from('categories') as any)
      .update({ name: category.name.trim(), color: category.color })
      .eq('id', id)
      .select('*')
      .single()
    if (error) throw error
    return data as Category
  }

  async function deleteCategory(id: string) {
    const { error } = await supabase.from('categories').delete().eq('id', id)
    if (error) throw error
  }

  async function getBrands() {
    const { data, error } = await supabase.from('brands' as any).select('*').order('name')
    if (error) throw error
    return data as unknown as Brand[]
  }

  async function createBrand(name: string) {
    const { data, error } = await (supabase.from('brands' as any) as any)
      .insert({ name: name.trim() })
      .select('*')
      .single()
    if (error) throw error
    return data as Brand
  }

  async function updateBrand(id: string, name: string) {
    const { data, error } = await (supabase.from('brands' as any) as any)
      .update({ name: name.trim() })
      .eq('id', id)
      .select('*')
      .single()
    if (error) throw error
    return data as Brand
  }

  async function deleteBrand(id: string) {
    const { error } = await (supabase.from('brands' as any) as any).delete().eq('id', id)
    if (error) throw error
  }

  async function getProducts(filters?: { category_id?: string; search?: string; active_only?: boolean }) {
    let query = supabase.from('products').select('*, categories(*), brands(*)').order('name')
    if (filters?.category_id) query = query.eq('category_id', filters.category_id)
    if (filters?.search) query = query.ilike('name', `%${filters.search}%`)
    if (filters?.active_only) query = query.eq('is_active', true)
    const { data, error } = await query
    if (error) throw error
    return data as Product[]
  }

  async function createProduct(product: Omit<Product, 'id' | 'created_at' | 'updated_at' | 'categories'>) {
    const { data, error } = await (supabase.from('products') as any)
      .insert(product)
      .select('*, categories(*), brands(*)')
      .single()
    if (error) throw error
    return data as Product
  }

  async function updateProduct(id: string, product: Partial<Omit<Product, 'id' | 'created_at' | 'categories'>>) {
    const { data, error } = await (supabase.from('products') as any)
      .update({ ...product, updated_at: new Date().toISOString() })
      .eq('id', id)
      .select('*, categories(*), brands(*)')
      .single()
    if (error) throw error
    return data as Product
  }

  async function deleteProduct(id: string) {
    const { error } = await supabase.from('products').delete().eq('id', id)
    if (error) throw error
  }

  async function getBundles() {
    const { data, error } = await supabase.from('bundles' as any)
      .select('*, bundle_items(*, products(id, name, sku, cost_price, stock, unit))')
      .order('name')
    if (error) throw error
    return data as unknown as Bundle[]
  }

  async function saveBundle(bundle: {
    id?: string
    name: string
    sku: string
    description: string
    margin_type: Bundle['margin_type']
    margin_value: number
    is_active: boolean
    store_visible: boolean
    items: Array<{ product_id: string; quantity: number }>
  }) {
    const { data, error } = await (supabase.rpc as any)('save_bundle', {
      p_bundle_id: bundle.id || null,
      p_name: bundle.name,
      p_sku: bundle.sku,
      p_description: bundle.description,
      p_margin_type: bundle.margin_type,
      p_margin_value: bundle.margin_value,
      p_is_active: bundle.is_active,
      p_store_visible: bundle.store_visible,
      p_items: bundle.items,
    })
    if (error) throw error
    return data as string
  }

  async function deleteBundle(id: string) {
    const { error } = await (supabase.rpc as any)('delete_bundle', { p_bundle_id: id })
    if (error) throw error
  }

  async function getTransactions(filters?: { type?: 'in' | 'out'; product_id?: string; limit?: number }) {
    let query = supabase.from('transactions').select('*, products(name, sku, unit)').order('created_at', { ascending: false })
    if (filters?.type) query = query.eq('type', filters.type)
    if (filters?.product_id) query = query.eq('product_id', filters.product_id)
    if (filters?.limit) query = query.limit(filters.limit)
    const { data, error } = await query
    if (error) throw error
    return data as Transaction[]
  }

  async function updateTransaction(id: string, tx: { quantity: number; price_per_unit: number; note?: string; reference?: string }) {
    const { data, error } = await (supabase.rpc as any)('update_transaction', {
      p_transaction_id: id,
      p_quantity: tx.quantity,
      p_price_per_unit: tx.price_per_unit,
      p_note: tx.note ?? '',
      p_reference: tx.reference ?? '',
    })
    if (error) throw error
    return data as Transaction
  }

  async function getTransactionLogs(limit = 200) {
    const { data, error } = await supabase
      .from('transaction_logs')
      .select('*, transactions(product_id, type, products(name, sku))')
      .order('created_at', { ascending: false })
      .limit(limit)
    if (error) throw error
    return data as TransactionLog[]
  }

  async function getSuppliers() {
    const { data, error } = await supabase.from('suppliers' as any).select('*').order('name')
    if (error) throw error
    return data as unknown as Supplier[]
  }

  async function createSupplier(supplier: Pick<Supplier, 'name' | 'phone' | 'address'>) {
    const { data, error } = await (supabase.from('suppliers' as any) as any)
      .insert({ name: supplier.name.trim(), phone: supplier.phone.trim(), address: supplier.address.trim() })
      .select('*')
      .single()
    if (error) throw error
    return data as Supplier
  }

  async function updateSupplier(id: string, supplier: Pick<Supplier, 'name' | 'phone' | 'address'>) {
    const { data, error } = await (supabase.from('suppliers' as any) as any)
      .update({ name: supplier.name.trim(), phone: supplier.phone.trim(), address: supplier.address.trim() })
      .eq('id', id)
      .select('*')
      .single()
    if (error) throw error
    return data as Supplier
  }

  async function deleteSupplier(id: string) {
    const { error } = await (supabase.from('suppliers' as any) as any).delete().eq('id', id)
    if (error) throw error
  }

  async function getPurchaseInvoices() {
    const { data, error } = await supabase
      .from('purchase_invoices' as any)
      .select('*, suppliers(*), purchase_invoice_items(*, products(id, name, sku, unit))')
      .order('created_at', { ascending: false })
    if (error) throw error
    return data as unknown as PurchaseInvoice[]
  }

  async function createPurchaseInvoice(invoice: {
    supplier_id: string
    reference: string
    note: string
    tax_type: 'percent' | 'nominal'
    tax_value: number
    due_date: string | null
    items: Array<{ product_id: string; quantity: number; price_per_unit: number }>
  }) {
    const { data, error } = await (supabase.rpc as any)('create_purchase_invoice', {
      p_supplier_id: invoice.supplier_id,
      p_reference: invoice.reference,
      p_note: invoice.note,
      p_tax_type: invoice.tax_type,
      p_tax_value: invoice.tax_value,
      p_due_date: invoice.due_date,
      p_items: invoice.items,
    })
    if (error) throw error
    return data as string
  }

  async function updatePurchaseStatus(id: string, status: PurchaseInvoice['status'], reportStatus: PurchaseInvoice['report_status']) {
    const { error } = await (supabase.rpc as any)('set_purchase_invoice_status', {
      p_invoice_id: id,
      p_status: status,
      p_report_status: reportStatus,
    })
    if (error) throw error
  }

  async function updatePurchasePrices(invoice: Pick<PurchaseInvoice, 'id' | 'tax_type' | 'tax_value' | 'purchase_invoice_items'>) {
    const { error } = await (supabase.rpc as any)('update_purchase_invoice_prices', {
      p_invoice_id: invoice.id,
      p_tax_type: invoice.tax_type,
      p_tax_value: invoice.tax_value,
      p_items: (invoice.purchase_invoice_items || []).map(item => ({
        id: item.id,
        price_per_unit: item.price_per_unit,
      })),
    })
    if (error) throw error
  }

  async function updatePurchasePaymentStatus(id: string, status: PurchaseInvoice['payment_status']) {
    const { error } = await (supabase.rpc as any)('set_purchase_invoice_payment_status', {
      p_invoice_id: id,
      p_payment_status: status,
    })
    if (error) throw error
  }

  async function createTransaction(tx: { product_id: string; type: 'in' | 'out'; quantity: number; price_per_unit: number; note?: string; reference?: string }) {
    const { data: rpcData, error: rpcError } = await (supabase.rpc as any)('create_transaction', {
      p_product_id: tx.product_id,
      p_type: tx.type,
      p_quantity: tx.quantity,
      p_price_per_unit: tx.price_per_unit,
      p_note: tx.note ?? '',
      p_reference: tx.reference ?? '',
    })

    if (rpcError) throw rpcError
    if (!rpcData?.id) throw new Error('Transaksi tidak berhasil dibuat. Silakan muat ulang dan periksa stok.')

    return rpcData as Transaction
  }

  async function getDashboardStats(): Promise<DashboardStats> {
    const [products, transactions] = await Promise.all([
      supabase.from('products').select('id, stock, min_stock, price, cost_price, is_active'),
      supabase.from('transactions').select('product_id, type, quantity, total_price, created_at').gte('created_at', new Date(Date.now() - 30 * 24 * 60 * 60 * 1000).toISOString()),
    ])
    if (products.error) throw products.error
    if (transactions.error) throw transactions.error

    const productRows = (products.data ?? []) as Array<{ is_active: boolean; stock: number; min_stock: number; cost_price: number }>
    const transactionRows = (transactions.data ?? []) as DashboardTransaction[]

    const activeProducts = productRows.filter(p => p.is_active)
    const lowStock = activeProducts.filter(p => p.stock <= p.min_stock)
    const totalValue = activeProducts.reduce((s, p) => s + p.stock * p.cost_price, 0)
    const stockIn = transactionRows.filter(t => t.type === 'in')
    const stockOut = transactionRows.filter(t => t.type === 'out')
    const revenueIn = stockIn.reduce((s, t) => s + Number(t.total_price), 0)
    const revenueOut = stockOut.reduce((s, t) => s + Number(t.total_price), 0)

    return {
      totalProducts: activeProducts.length,
      lowStockCount: lowStock.length,
      totalInventoryValue: totalValue,
      stockInCount: stockIn.reduce((s, t) => s + t.quantity, 0),
      stockOutCount: stockOut.reduce((s, t) => s + t.quantity, 0),
      revenueIn,
      revenueOut,
      transactions: transactionRows,
    }
  }

  function formatCurrency(value: number) {
    return new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'IDR', minimumFractionDigits: 0 }).format(value)
  }

  function formatDate(date: string) {
    return new Date(date).toLocaleDateString('id-ID', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })
  }

  return {
    getCategories, createCategory, updateCategory, deleteCategory,
    getBrands, createBrand, updateBrand, deleteBrand,
    getProducts, createProduct, updateProduct, deleteProduct,
    getBundles, saveBundle, deleteBundle,
    getTransactions, createTransaction, updateTransaction, getTransactionLogs,
    getSuppliers, createSupplier, updateSupplier, deleteSupplier, getPurchaseInvoices, createPurchaseInvoice,
    updatePurchaseStatus, updatePurchasePrices, updatePurchasePaymentStatus,
    getDashboardStats, formatCurrency, formatDate,
  }
}
