<script setup lang="ts">
import { computed } from 'vue'
import { initial } from '../lib/colocs'

const props = withDefaults(defineProps<{
  name: string
  color?: string | null
  src?: string | null
  alt?: string
  size?: string
  rounded?: boolean
}>(), {
  alt: '',
  size: '40px',
  rounded: false,
})

const letter = computed(() => initial(props.name))
const disk = computed(() => {
  const color = props.color?.trim()
  if (!color) return null
  return {
    '--letter-bg': color,
    '--letter-ink': inkOn(color),
  }
})

function inkOn(hex: string) {
  const value = hex.replace('#', '')
  const full = value.length === 3 ? value.split('').map((char) => char + char).join('') : value
  if (!/^[0-9a-fA-F]{6}$/.test(full)) return '#fff'
  const red = parseInt(full.slice(0, 2), 16)
  const green = parseInt(full.slice(2, 4), 16)
  const blue = parseInt(full.slice(4, 6), 16)
  const luminance = (0.2126 * red + 0.7152 * green + 0.0722 * blue) / 255
  return luminance > 0.62 ? '#1a1a1a' : '#fff'
}
</script>

<template>
  <q-avatar v-if="src" :size="size" :rounded="rounded">
    <img :src="src" :alt="alt" />
  </q-avatar>
  <q-avatar
    v-else
    class="letter-avatar"
    :class="{ 'letter-avatar--colored': disk }"
    :size="size"
    :rounded="rounded"
    :color="disk ? undefined : 'primary'"
    :text-color="disk ? undefined : 'white'"
    :style="disk ?? undefined"
  >
    {{ letter }}
  </q-avatar>
</template>

<style scoped>
.letter-avatar--colored {
  background: var(--letter-bg);
  color: var(--letter-ink);
}
</style>
