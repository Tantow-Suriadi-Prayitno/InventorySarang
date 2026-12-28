<template>
  <div class="stat-card card" :class="`stat-${color}`">
    <div class="stat-header">
      <div class="stat-icon-wrap" :class="`icon-${color}`">
        <component :is="iconComponent" />
      </div>
      <span class="stat-label">{{ label }}</span>
    </div>
    <div v-if="loading" class="stat-skeleton"></div>
    <div v-else class="stat-value">{{ value }}</div>
    <div class="stat-sub">{{ sub }}</div>
    <div class="stat-line" :class="`line-${color}`"></div>
  </div>
</template>

<script setup lang="ts">

import { computed, defineComponent, h } from 'vue'

const props = defineProps<{
  label: string
  value: string
  sub: string
  color: 'cyan' | 'green' | 'orange' | 'pink'
  icon: string
  loading?: boolean
}>()

const iconComponent = computed(() => {
  const icons: Record<string, any> = {
    box: defineComponent({
      render: () => h('svg', { width: 18, height: 18, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': 2 }, [
        h('path', { d: 'M21 16V8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16z' }),
        h('polyline', { points: '3.27 6.96 12 12.01 20.73 6.96' }),
        h('line', { x1: 12, y1: '22.08', x2: 12, y2: 12 }),
      ]),
    }),
    money: defineComponent({
      render: () => h('svg', { width: 18, height: 18, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': 2 }, [
        h('line', { x1: 12, y1: 1, x2: 12, y2: 23 }),
        h('path', { d: 'M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6' }),
      ]),
    }),
    'arrow-down': defineComponent({
      render: () => h('svg', { width: 18, height: 18, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': 2 }, [
        h('path', { d: 'M12 5v14M5 12l7 7 7-7' }),
      ]),
    }),
    'arrow-up': defineComponent({
      render: () => h('svg', { width: 18, height: 18, viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': 2 }, [
        h('path', { d: 'M12 19V5M5 12l7-7 7 7' }),
      ]),
    }),
  }
  return icons[props.icon] || icons.box
})
</script>

<style scoped>
.stat-card {
  position: relative;
  overflow: hidden;
  padding: 20px;
}
.stat-header {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 16px;
}
.stat-icon-wrap {
  width: 36px;
  height: 36px;
  border-radius: 8px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}
.icon-cyan { background: rgba(0,204,255,0.15); color: var(--neon-cyan); border: 1px solid rgba(0,204,255,0.3); }
.icon-green { background: rgba(0,255,136,0.15); color: var(--neon-green); border: 1px solid rgba(0,255,136,0.3); }
.icon-orange { background: rgba(255,107,53,0.15); color: var(--neon-orange); border: 1px solid rgba(255,107,53,0.3); }
.icon-pink { background: rgba(255,0,153,0.15); color: var(--neon-pink); border: 1px solid rgba(255,0,153,0.3); }

.stat-label {
  font-size: 11px;
  color: var(--text-muted);
  text-transform: uppercase;
  letter-spacing: 0.08em;
  font-weight: 500;
  line-height: 1.3;
}
.stat-value {
  font-family: var(--font-display);
  font-size: 22px;
  font-weight: 700;
  color: var(--text-primary);
  line-height: 1;
  margin-bottom: 6px;
  letter-spacing: -0.02em;
}
.stat-sub { font-size: 11px; color: var(--text-muted); }
.stat-skeleton {
  height: 28px;
  width: 60%;
  background: linear-gradient(90deg, var(--bg-700) 25%, var(--bg-600) 50%, var(--bg-700) 75%);
  background-size: 200% 100%;
  border-radius: 4px;
  animation: shimmer 1.5s infinite;
  margin-bottom: 6px;
}
@keyframes shimmer {
  0% { background-position: 200% 0; }
  100% { background-position: -200% 0; }
}

.stat-line {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  height: 2px;
}
.line-cyan { background: linear-gradient(90deg, transparent, var(--neon-cyan), transparent); }
.line-green { background: linear-gradient(90deg, transparent, var(--neon-green), transparent); }
.line-orange { background: linear-gradient(90deg, transparent, var(--neon-orange), transparent); }
.line-pink { background: linear-gradient(90deg, transparent, var(--neon-pink), transparent); }
</style>
