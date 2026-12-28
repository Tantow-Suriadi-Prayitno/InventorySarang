import { createClient } from '@supabase/supabase-js'
import { getSupabaseAdminConfig } from './supabase-admin-config'

interface StockAlert {
  id: string
  name: string
  sku: string
  stock: number
  minStock: number
  unit: string
  status: 'HABIS' | 'HAMPIR HABIS'
  averagePerDay: number
  trendPercent: number
  targetStock: number
  recommendation: number
}

function escapeHtml(value: string) {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#039;')
}

async function getOwnerEmail(admin: ReturnType<typeof createClient>, config: ReturnType<typeof useRuntimeConfig>) {
  const configuredOwner = String(config.inventoryNotificationOwnerEmail || '').trim().toLowerCase()
  if (configuredOwner) return configuredOwner

  const configuredInitialOwner = String(config.initialSuperAdminEmail || '').trim().toLowerCase()
  if (configuredInitialOwner) return configuredInitialOwner

  const pageSize = 1000
  for (let page = 1; ; page += 1) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: pageSize })
    if (error) throw new Error(`Gagal mencari owner: ${error.message}`)
    const owner = data.users.find(user => user.app_metadata?.role === 'SuperAdmin' && user.email)
    if (owner?.email) return owner.email.trim().toLowerCase()
    if (data.users.length < pageSize) return ''
  }
}

export async function sendDailyInventoryNotification() {
  const config = useRuntimeConfig()
  const { supabaseUrl, serviceKey } = getSupabaseAdminConfig()
  const admin = createClient(supabaseUrl, serviceKey)

  const ownerEmail = await getOwnerEmail(admin, config)
  if (!ownerEmail) throw new Error('Email owner belum dapat ditemukan. Tambahkan NUXT_INVENTORY_NOTIFICATION_OWNER_EMAIL.')

  const resendApiKey = String(config.resendApiKey || process.env.NUXT_RESEND_API_KEY || '').trim()
  const fromEmail = String(config.inventoryNotificationFromEmail || process.env.NUXT_INVENTORY_NOTIFICATION_FROM_EMAIL || '').trim()
  if (!resendApiKey) throw new Error('NUXT_RESEND_API_KEY belum dikonfigurasi.')
  if (!fromEmail) throw new Error('NUXT_INVENTORY_NOTIFICATION_FROM_EMAIL belum dikonfigurasi.')

  const now = new Date()
  const recentStart = new Date(now)
  recentStart.setUTCDate(recentStart.getUTCDate() - 30)
  const previousStart = new Date(now)
  previousStart.setUTCDate(previousStart.getUTCDate() - 60)

  const { data: products, error: productError } = await admin
    .from('products')
    .select('id, name, sku, stock, min_stock, unit, is_active')
    .eq('is_active', true)
  if (productError) throw new Error(`Gagal membaca produk: ${productError.message}`)

  const { data: transactions, error: transactionError } = await admin
    .from('transactions')
    .select('product_id, quantity, created_at')
    .eq('type', 'out')
    .gte('created_at', previousStart.toISOString())
  if (transactionError) throw new Error(`Gagal membaca tren penjualan: ${transactionError.message}`)

  const recentSold = new Map<string, number>()
  const previousSold = new Map<string, number>()
  for (const transaction of transactions || []) {
    if (!transaction.product_id) continue
    const createdAt = new Date(transaction.created_at)
    const map = createdAt >= recentStart ? recentSold : previousSold
    map.set(transaction.product_id, (map.get(transaction.product_id) || 0) + Number(transaction.quantity || 0))
  }

  const alerts: StockAlert[] = (products || [])
    .filter(product => Number(product.stock) <= Number(product.min_stock))
    .map(product => {
      const stock = Number(product.stock)
      const minStock = Number(product.min_stock)
      const recentAverage = (recentSold.get(product.id) || 0) / 30
      const previousAverage = (previousSold.get(product.id) || 0) / 30
      let trendPercent = 0
      if (previousAverage > 0) trendPercent = ((recentAverage - previousAverage) / previousAverage) * 100
      else if (recentAverage > 0) trendPercent = 100

      const trendMultiplier = Math.min(1.5, Math.max(0.8, 1 + trendPercent / 100))
      const targetStock = recentAverage > 0
        ? Math.max(minStock, Math.ceil(recentAverage * 14 * trendMultiplier))
        : Math.max(minStock, 1)
      const recommendation = Math.max(0, targetStock - stock)

      return {
        id: product.id,
        name: product.name,
        sku: product.sku,
        stock,
        minStock,
        unit: product.unit || 'pcs',
        status: stock <= 0 ? 'HABIS' : 'HAMPIR HABIS',
        averagePerDay: recentAverage,
        trendPercent,
        targetStock,
        recommendation,
      }
    })
    .sort((a, b) => {
      if (a.status !== b.status) return a.status === 'HABIS' ? -1 : 1
      return a.name.localeCompare(b.name)
    })

  const rows = alerts.length
    ? alerts.map(alert => `
      <tr>
        <td>${escapeHtml(alert.status)}</td>
        <td>${escapeHtml(alert.name)}<br><small>${escapeHtml(alert.sku)}</small></td>
        <td>${alert.stock} ${escapeHtml(alert.unit)}</td>
        <td>${alert.averagePerDay.toFixed(1)} ${escapeHtml(alert.unit)}/hari</td>
        <td>${alert.trendPercent >= 0 ? '+' : ''}${alert.trendPercent.toFixed(0)}%</td>
        <td><strong>${alert.recommendation} ${escapeHtml(alert.unit)}</strong></td>
      </tr>
    `).join('')
    : '<tr><td colspan="6" style="padding:20px;text-align:center;">Tidak ada produk yang habis atau hampir habis.</td></tr>'

  const dateLabel = now.toLocaleDateString('id-ID', {
    timeZone: 'Asia/Jakarta',
    day: '2-digit',
    month: 'long',
    year: 'numeric',
  })
  const html = `
    <div style="font-family:Arial,sans-serif;color:#172033;max-width:900px;margin:auto;">
      <h2 style="margin-bottom:4px;">Sarang Vapers - Laporan Stok Harian</h2>
      <p style="color:#64748b;margin-top:0;">Closing toko ${escapeHtml(dateLabel)} pukul 23.00 WIB</p>
      <p>Rekomendasi pesanan memakai rata-rata penjualan 30 hari terakhir, tren 30 hari sebelumnya, dan target ketersediaan 14 hari.</p>
      <table style="width:100%;border-collapse:collapse;font-size:13px;">
        <thead>
          <tr style="background:#f1f5f9;text-align:left;">
            <th style="padding:10px;border:1px solid #e2e8f0;">Status</th>
            <th style="padding:10px;border:1px solid #e2e8f0;">Produk / SKU</th>
            <th style="padding:10px;border:1px solid #e2e8f0;">Stok saat ini</th>
            <th style="padding:10px;border:1px solid #e2e8f0;">Rata-rata keluar</th>
            <th style="padding:10px;border:1px solid #e2e8f0;">Tren</th>
            <th style="padding:10px;border:1px solid #e2e8f0;">Rekomendasi pesan</th>
          </tr>
        </thead>
        <tbody>${rows}</tbody>
      </table>
      <p style="margin-top:16px;color:#64748b;font-size:12px;">Rekomendasi adalah estimasi otomatis berdasarkan data transaksi internal dan perlu disesuaikan dengan kapasitas serta lead time supplier.</p>
    </div>
  `

  const response = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${resendApiKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from: fromEmail,
      to: [ownerEmail],
      subject: `Laporan Stok Harian - ${dateLabel} (${alerts.length} produk perlu perhatian)`,
      html,
    }),
  })

  if (!response.ok) {
    const body = await response.text()
    throw new Error(`Gagal mengirim email owner: ${response.status} ${body}`)
  }

  return {
    sentTo: ownerEmail,
    alertCount: alerts.length,
    outOfStockCount: alerts.filter(alert => alert.status === 'HABIS').length,
  }
}
