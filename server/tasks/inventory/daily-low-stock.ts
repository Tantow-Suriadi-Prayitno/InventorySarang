import { sendDailyInventoryNotification } from '../../utils/inventory-notification'

export default defineTask({
  meta: {
    name: 'inventory:daily-low-stock',
    description: 'Kirim laporan stok habis dan hampir habis ke owner setiap hari pukul 23.00 WIB',
  },
  async run() {
    const result = await sendDailyInventoryNotification()
    return { result }
  },
})
