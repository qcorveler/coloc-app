<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import {
  eventFill,
  intervalOnDay,
  memberColor,
  taskMinutes,
  type CalendarEvent,
  type CalendarTask,
  type RotationWeek,
} from '../../lib/calendar'
import { clock, formatShort, todayIso } from '../../lib/dates'
import { eventBounds, laneCount, layoutWeek, type SpanSource } from '../../lib/spans'

const props = defineProps<{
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

const HOUR_HEIGHT = 48
const hours = Array.from({ length: 24 }, (_, hour) => hour)
const scroller = ref<HTMLElement | null>(null)
const today = todayIso()

type Bar = SpanSource & {
  event: CalendarEvent | null
  rotation: RotationWeek | null
}

onMounted(() => {
  if (scroller.value) scroller.value.scrollTop = 7 * HOUR_HEIGHT
})

const multiDay = computed(() => layoutWeek(multiDaySources(), props.days))
const multiDayLanes = computed(() => laneCount(multiDay.value))

function multiDaySources(): Bar[] {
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
    const label = event.all_day
      ? event.title
      : `${clock(event.starts_at)}–${clock(event.ends_at)} ${event.title}`
    return [{
      key: `event-${event.id}-${event.occurrence_on}`,
      label,
      color: eventFill(event.color),
      start: bounds.start,
      end: bounds.end,
      event,
      rotation: null,
    } satisfies Bar]
  })
  return [...rotations, ...events]
}

function singleAllDay(day: string) {
  return props.events.filter((event) => {
    if (!event.all_day) return false
    const bounds = eventBounds(event)
    return bounds.start === day && bounds.end === day
  })
}

function singleRotations(day: string) {
  return props.rotations.filter((rotation) => rotation.starts_on === day && rotation.ends_on === day)
}

type Timed = {
  key: string
  label: string
  color: string | null
  done: boolean
  start: number
  end: number
  event: CalendarEvent | null
  task: CalendarTask | null
}

function timedOn(day: string) {
  const events = props.events
    .filter((event) => {
      if (event.all_day) return false
      const bounds = eventBounds(event)
      return bounds.end <= bounds.start
    })
    .flatMap((event): Timed[] => {
      const interval = intervalOnDay(event.starts_at, event.ends_at, day)
      if (!interval) return []
      return [{
        key: `event-${event.id}-${event.occurrence_on}`,
        label: `${clock(event.starts_at)} ${event.title}`,
        color: event.color,
        done: false,
        ...interval,
        event,
        task: null,
      }]
    })
  const tasks = props.tasks
    .filter((task) => task.occurrence_on === day)
    .map((task): Timed => {
      const span = taskMinutes(task.due_at)
      return {
        key: `task-${task.id}-${task.occurrence_on}`,
        label: `${clock(task.due_at)} ${task.title}`,
        color: task.color,
        done: task.done,
        ...span,
        event: null,
        task,
      }
    })
  return layout([...events, ...tasks].sort((a, b) => a.start - b.start || b.end - a.end))
}

function layout(items: Timed[]) {
  const groups: Timed[][] = []
  let group: Timed[] = []
  let groupEnd = -1
  for (const item of items) {
    if (group.length > 0 && item.start >= groupEnd) {
      groups.push(group)
      group = []
      groupEnd = -1
    }
    group.push(item)
    groupEnd = Math.max(groupEnd, item.end)
  }
  if (group.length > 0) groups.push(group)

  return groups.flatMap((current) => {
    const columnEnds: number[] = []
    const placed = current.map((item) => {
      let column = columnEnds.findIndex((end) => end <= item.start)
      if (column === -1) {
        column = columnEnds.length
        columnEnds.push(item.end)
      } else {
        columnEnds[column] = item.end
      }
      return { ...item, column }
    })
    return placed.map((item) => ({ ...item, columns: columnEnds.length }))
  })
}

function blockStyle(item: Timed & { column: number; columns: number }) {
  const width = 100 / item.columns
  return {
    top: `${(item.start / 60) * HOUR_HEIGHT}px`,
    height: `${Math.max(((item.end - item.start) / 60) * HOUR_HEIGHT, 22)}px`,
    left: `calc(${item.column * width}% + 2px)`,
    width: `calc(${width}% - 4px)`,
    background: item.color || undefined,
  }
}

function openTimed(item: Timed) {
  if (item.event) emit('openEvent', item.event)
  else if (item.task) emit('openTask', item.task)
}

function openBar(bar: Bar) {
  if (bar.event) emit('openEvent', bar.event)
  else if (bar.rotation) emit('openRotation', bar.rotation)
}
</script>

<template>
  <div class="time-scroll calendar">
    <div class="time-grid" :style="{ '--days': String(days.length) }">
      <div class="time-head">
        <div></div>
        <button
          v-for="day in days"
          :key="day"
          type="button"
          class="day-number"
          :class="{ today: day === today }"
          @click="emit('openDay', day)"
        >
          {{ formatShort(day) }}
        </button>
      </div>
      <div class="all-day">
        <div class="gutter">Journée</div>
        <div class="all-day-board">
          <div
            v-if="multiDay.length"
            class="span-grid"
            :style="{ gridTemplateRows: `repeat(${multiDayLanes}, 20px)` }"
          >
            <button
              v-for="bar in multiDay"
              :key="bar.key"
              type="button"
              class="span-bar"
              :class="{ rotation: bar.rotation, continued: !bar.first, 'continues-after': bar.continuesAfter }"
              :style="{
                gridColumn: `${bar.startCol} / ${bar.endCol}`,
                gridRow: bar.lane,
                background: bar.color || undefined,
              }"
              :title="bar.label"
              :aria-label="bar.label"
              @click="openBar(bar)"
            >
              {{ bar.first ? bar.label : '' }}
            </button>
          </div>
          <div class="all-day-cells">
            <div
              v-for="day in days"
              :key="`all-${day}`"
              class="all-day-cell"
            >
              <button
                v-for="event in singleAllDay(day)"
                :key="`${event.id}-${event.occurrence_on}`"
                type="button"
                class="chip"
                :style="event.color ? { background: eventFill(event.color) } : undefined"
                :title="event.title"
                @click="emit('openEvent', event)"
              >
                {{ event.title }}
              </button>
              <button
                v-for="rotation in singleRotations(day)"
                :key="`${rotation.id}-${rotation.starts_on}`"
                type="button"
                class="chip rotation"
                :style="{ background: memberColor(rotation.user.id, rotation.user.color) }"
                :title="`${rotation.title} · ${rotation.user.first_name}`"
                @click="emit('openRotation', rotation)"
              >
                {{ rotation.title }} · {{ rotation.user.first_name }}
              </button>
            </div>
          </div>
        </div>
      </div>
      <div ref="scroller" class="hour-pane">
        <div class="hour-body">
          <div class="gutter hours">
            <div v-for="hour in hours" :key="hour" class="hour-label">{{ hour }} h</div>
          </div>
          <div v-for="day in days" :key="`col-${day}`" class="day-col">
            <button
              v-for="item in timedOn(day)"
              :key="item.key"
              type="button"
              class="block"
              :class="{ done: item.done }"
              :style="blockStyle(item)"
              @click="openTimed(item)"
            >
              {{ item.label }}
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
