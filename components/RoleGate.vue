<template>
  <div>
    <slot v-if="allowed" />
    <div v-else class="access-denied">
      <div class="access-denied-title">Akses ditolak</div>
      <div class="access-denied-body">Hak akses Anda saat ini tidak mengizinkan halaman ini.</div>
    </div>
  </div>
</template>

<script setup lang="ts">
const props = defineProps<{ allowed: boolean; fallback?: string }>()
</script>

<style scoped>
.access-denied {
  padding: 24px;
  border: 1px solid rgba(255, 95, 95, 0.25);
  background: rgba(255, 95, 95, 0.08);
  border-radius: var(--radius-sm);
  color: var(--text-secondary);
}
.access-denied-title {
  font-weight: 700;
  color: var(--text-primary);
  margin-bottom: 6px;
}
</style>
