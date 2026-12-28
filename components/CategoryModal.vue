<template>
  <Teleport to="body">
    <div v-if="show" class="modal-overlay animate-fade" role="dialog" aria-modal="true" aria-labelledby="category-modal-title" @click.self="close" @keydown.esc="close">
      <div class="modal-box animate-slide-up">
        <h2 id="category-modal-title" class="modal-title">Tambah Kategori Baru</h2>

        <form @submit.prevent="save">
          <div class="form-group" style="margin-bottom: 16px;">
            <label class="form-label" for="category-name">Nama Kategori *</label>
            <input
              id="category-name"
              ref="nameInput"
              v-model="form.name"
              type="text"
              class="input"
              required
              placeholder="Contoh: Pod, Mod, Liquid"
              autocomplete="off"
            />
          </div>

          <div class="form-group" style="margin-bottom: 24px;">
            <label class="form-label">Warna</label>
            <div class="color-row">
              <button
                v-for="color in presetColors"
                :key="color"
                type="button"
                class="color-swatch"
                :class="{ active: form.color === color }"
                :style="{ background: color, borderColor: form.color === color ? color : 'transparent' }"
                :aria-label="`Pilih warna ${color}`"
                @click="form.color = color"
              ></button>
              <label class="color-custom" :style="{ borderColor: isCustomColor ? form.color : 'var(--border-color)' }">
                <input v-model="form.color" type="color" class="color-input" aria-label="Pilih warna kustom" />
                <span>Kustom</span>
              </label>
            </div>
            <div class="color-preview">
              <span class="badge" :style="{ color: form.color, borderColor: form.color + '50', background: form.color + '15' }">
                {{ form.name || 'Contoh Kategori' }}
              </span>
            </div>
          </div>

          <div v-if="error" class="form-error" role="alert">{{ error }}</div>

          <div class="flex gap-3 justify-between">
            <button type="button" class="btn btn-ghost" @click="close">Batal</button>
            <button type="submit" class="btn btn-primary" :disabled="saving">
              {{ saving ? 'Menyimpan...' : 'Simpan Kategori' }}
            </button>
          </div>
        </form>
      </div>
    </div>
  </Teleport>
</template>

<script setup lang="ts">
import type { Category } from '~/composables/useInventory'

const props = defineProps<{
  show: boolean
  categories: Array<{ id: string; name: string }>
}>()

const emit = defineEmits<{
  (e: 'close'): void
  (e: 'created', category: Category): void
}>()

const { createCategory } = useInventory()

const presetColors = ['#00ff88', '#00ccff', '#ff6b35', '#ffcc00', '#ff0099', '#ff2244', '#a855f7', '#22d3ee']
const DEFAULT_FORM = { name: '', color: '#00ff88' }

const form = ref({ ...DEFAULT_FORM })
const saving = ref(false)
const error = ref('')
const nameInput = ref<HTMLInputElement | null>(null)

const isCustomColor = computed(() => !presetColors.includes(form.value.color))

// Reset form & fokus input setiap kali modal dibuka
watch(
  () => props.show,
  (open) => {
    if (open) {
      form.value = { ...DEFAULT_FORM }
      error.value = ''
      nextTick(() => nameInput.value?.focus())
    }
  }
)

function close() {
  emit('close')
}

async function save() {
  saving.value = true
  error.value = ''
  try {
    const name = form.value.name.trim()

    // Validasi nama tidak kosong
    if (!name) {
      error.value = 'Nama kategori wajib diisi.'
      nameInput.value?.focus()
      return
    }

    // Validasi duplikat (guard tambahan, DB tetap punya constraint UNIQUE)
    const normalized = name.toLowerCase()
    const duplicate = props.categories.some(c => c.name.toLowerCase() === normalized)
    if (duplicate) {
      error.value = `Kategori "${name}" sudah ada.`
      return
    }

    const created = await createCategory({ name, color: form.value.color })
    emit('created', created)
    close()
  } catch (e: any) {
    // Tangani error constraint UNIQUE dari DB
    const message = e?.message || ''
    error.value = /duplicate/i.test(message)
      ? `Kategori "${form.value.name.trim()}" sudah ada.`
      : message || 'Gagal menyimpan kategori.'
  } finally {
    saving.value = false
  }
}
</script>

<style scoped>
.color-row {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}
.color-swatch {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: 2px solid transparent;
  cursor: pointer;
  transition: transform var(--transition), box-shadow var(--transition);
}
.color-swatch:hover {
  transform: scale(1.1);
}
.color-swatch.active {
  box-shadow: 0 0 12px var(--bg-900), 0 0 0 2px var(--text-primary);
}
.color-custom {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 6px 10px;
  border-radius: 8px;
  border: 1px solid var(--border-color);
  background: var(--bg-600);
  cursor: pointer;
  font-size: 12px;
  color: var(--text-secondary);
}
.color-input {
  width: 24px;
  height: 24px;
  border: none;
  padding: 0;
  background: transparent;
  cursor: pointer;
}
.color-preview {
  margin-top: 12px;
}
.form-error {
  margin-bottom: 12px;
  padding: 10px 12px;
  border-radius: 8px;
  border: 1px solid rgba(255, 95, 95, 0.35);
  background: rgba(255, 95, 95, 0.12);
  color: #ff8f8f;
  font-size: 13px;
}
</style>
