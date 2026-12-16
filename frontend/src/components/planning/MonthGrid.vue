<script setup lang="ts">
import { computed } from 'vue'
import {
  eventFill,
  memberColor,
  type CalendarEvent,
  type CalendarTask,
  type RotationWeek,
} from '../../lib/calendar'
import { clock, todayIso } from '../../lib/dates'
import { eventBounds, laneCount, layoutWeek, type SpanSource } from '../../lib/spans'

const props = defineProps<{
  month: string
  days: string[]
  events: CalendarEvent[]
  rotations: RotationWeek[]
  tasks: CalendarTask[]
}>()

const emit = defineEmits<{
  openDay: [day: string]
  openEvent: [event: CalendarEvent]
  openRotation: [rotation: RotationWeek]
  openTask: [task: CalendarTask]
}>()

const labels = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.']
const today = todayIso()

type Chip = {
  key: string
  label: string
  color: string
  done: boolean
  event: CalendarEvent | null
  rotation: RotationWeek | null
  task: CalendarTask | null
}

type Bar = SpanSource & {
  event: CalendarEvent | null
  rotation: RotationWeek | null
}

const multiDay = computed(() => {
  const rotations = props.rotations
    .filter((rotation) => rotation.ends_on > rotation.starts_on)
    .map((rotation): Bar => ({
      key: `rotation-${rotation.id}-${rotation.starts_on}`,
      label: `${rotation.title} · ${rotation.user.first_name}`,
      color: memberColor(rotation.user.id, rotation.user.color),
      start: rotation.starts_on,
      end: rotation.ends_on,
      event: null,
      rotation,
    }))
  const events = props.events.flatMap((event) => {
    const bounds = eventBounds(event)
    if (bounds.end <= bounds.start) return []
    return [{
      key: `event-${event.id}-${event.occurrence_on}`,
      label: event.all_day ? event.title : `${clock(event.starts_at)} ${event.title}`,
      color: eventFill(event.color),
      start: bounds.start,
      end: bounds.end,
      event,
      rotation: null,
    } satisfies Bar]
  })
  return [...rotations, ...events]
})

const weeks = computed(() => {
  const rows: string[][] = []
  for (let index = 0; index < props.days.length; index += 7) {
    const slice = props.days.slice(index, index + 7)
    if (slice.length > 0) rows.push(slice)
  }
  return rows.map((days) => {
    const bars = layoutWeek(multiDay.value, days)
    return { days, bars, rows: laneCount(bars) + 2 }
  })
})

const chipsByDay = computed(() => {
  const grouped = new Map<string, Chip[]>()
  for (const day of props.days) grouped.set(day, [])
  for (const rotation of props.rotations) {
    if (rotation.starts_on !== rotation.ends_on) continue
    grouped.get(rotation.starts_on)?.push({
      key: `rotation-${rotation.id}-${rotation.starts_on}`,
      label: `${rotation.title} · ${rotation.user.first_name}`,
      color: memberColor(rotation.user.id, rotation.user.color),
      done: false,
      event: null,
      rotation,
      task: null,
    })
  }
  const singles = props.events
    .flatMap((event) => {
      const bounds = eventBounds(event)
      return bounds.start === bounds.end ? [{ event, day: bounds.start }] : []
    })
    .sort((a, b) => a.event.starts_at.localeCompare(b.event.starts_at))
  for (const { event, day } of singles) {
    grouped.get(day)?.push({
      key: `event-${event.id}-${event.occurrence_on}`,
      label: event.all_day ? event.title : `${clock(event.starts_at)} ${event.title}`,
      color: eventFill(event.color),
      done: false,
      event,
      rotation: null,
      task: null,
    })
  }
  const taskChips = props.tasks
    .slice()
    .sort((a, b) => a.due_at.localeCompare(b.due_at))
  for (const task of taskChips) {
    grouped.get(task.occurrence_on)?.push({
      key: `task-${task.id}-${task.occurrence_on}`,
      label: `${clock(task.due_at)} ${task.title}`,
      color: eventFill(task.color),
      done: task.done,
      event: null,
      rotation: null,
      task,
    })
  }
  return grouped
})

function chips(day: string) {
  return chipsByDay.value.get(day) ?? []
}

function openChip(chip: Chip) {
  if (chip.event) emit('openEvent', chip.event)
  else if (chip.rotation) emit('openRotation', chip.rotation)
  else if (chip.task) emit('openTask', chip.task)
}

function openBar(bar: Bar) {
  if (bar.event) emit('openEvent', bar.event)
  else if (bar.rotation) emit('openRotation', bar.rotation)
}
</script>

<template>
  <div class="calendar">
    <div class="month-head">
      <span v-for="label in labels" :key="label">{{ label }}</span>
    </div>
    <div class="month">
      <div v-for="week in weeks" :key="week.days[0]" class="week-row">
        <div
          v-for="(day, index) in week.days"
          :key="day"
          class="day-cell"
          :class="{ outside: !day.startsWith(month) }"
          :style="{ gridColumn: index + 1, gridRow: `1 / span ${week.rows}` }"
          @click="emit('openDay', day)"
        />
        <button
          v-for="(day, index) in week.days"
          :key="`n-${day}`"
          type="button"
          class="day-number"
          :class="{ outside: !day.startsWith(month), today: day === today }"
          :style="{ gridColumn: index + 1, gridRow: 1 }"
          @click.stop="emit('openDay', day)"
        >
          {{ Number(day.slice(8)) }}
        </button>
        <button
          v-for="bar in week.bars"
          :key="`${bar.key}-${week.days[0]}`"
          type="button"
          class="span-bar"
          :class="{ rotation: bar.rotation, continued: !bar.first, 'continues-after': bar.continuesAfter }"
          :style="{
            gridColumn: `${bar.startCol} / ${bar.endCol}`,
            gridRow: bar.lane + 1,
            background: bar.color || undefined,
          }"
          :title="bar.label"
          :aria-label="bar.label"
          @click.stop="openBar(bar)"
        >
          {{ bar.first ? bar.label : '' }}
        </button>
        <div
          v-for="(day, index) in week.days"
          :key="`c-${day}`"
          class="day-chips"
          :class="{ outside: !day.startsWith(month) }"
          :style="{ gridColumn: index + 1, gridRow: week.rows }"
          @click="emit('openDay', day)"
        >
          <button
            v-for="chip in chips(day).slice(0, 3)"
            :key="chip.key"
            type="button"
            class="chip"
            :class="{ rotation: chip.rotation, done: chip.done }"
            :style="chip.color ? { background: chip.color } : undefined"
            :title="chip.label"
            @click.stop="openChip(chip)"
          >
            {{ chip.label }}
          </button>
          <button
            v-if="chips(day).length > 3"
            type="button"
            class="more"
            @click.stop="emit('openDay', day)"
          >
            + {{ chips(day).length - 3 }}
          </button>
        </div>
      </div>
    </div>
  </div>
</template>
