<script setup lang="ts">
import { computed } from 'vue'
import { memberColor, overlapsDay, type CalendarEvent, type CalendarTask, type RotationWeek } from '../../lib/calendar'
import { clock } from '../../lib/dates'

const props = defineProps<{
  day: string
  events: CalendarEvent[]
  rotations: RotationWeek[]
  tasks: CalendarTask[]
}>()

const emit = defineEmits<{
  openEvent: [event: CalendarEvent]
  openRotation: [rotation: RotationWeek]
  openTask: [task: CalendarTask]
}>()

type AgendaRow = {
  key: string
  when: string
  label: string
  color: string
  done: boolean
  event: CalendarEvent | null
  rotation: RotationWeek | null
  task: CalendarTask | null
}

const rows = computed(() => {
  const rotations = props.rotations
    .filter((rotation) => props.day >= rotation.starts_on && props.day <= rotation.ends_on)
    .map((rotation): AgendaRow => ({
      key: `rotation-${rotation.id}-${rotation.starts_on}`,
      when: 'Journée',
      label: `${rotation.title} · ${rotation.user.first_name}`,
      color: memberColor(rotation.user.id, rotation.user.color),
      done: false,
      event: null,
      rotation,
      task: null,
    }))

  const allDay = props.events
    .filter((event) => event.all_day && overlapsDay(event.starts_at, event.ends_at, props.day))
    .map((event): AgendaRow => ({
      key: `event-${event.id}-${event.occurrence_on}`,
      when: 'Journée',
      label: event.title,
      color: event.color || '',
      done: false,
      event,
      rotation: null,
      task: null,
    }))

  const timed = props.events
    .filter((event) => !event.all_day && overlapsDay(event.starts_at, event.ends_at, props.day))
    .slice()
    .sort((a, b) => a.starts_at.localeCompare(b.starts_at))
    .map((event): AgendaRow => ({
      key: `event-${event.id}-${event.occurrence_on}`,
      when: `${clock(event.starts_at)} – ${clock(event.ends_at)}`,
      label: event.title,
      color: event.color || '',
      done: false,
      event,
      rotation: null,
      task: null,
    }))

  const tasks = props.tasks
    .filter((task) => task.occurrence_on === props.day)
    .slice()
    .sort((a, b) => a.due_at.localeCompare(b.due_at))
    .map((task): AgendaRow => ({
      key: `task-${task.id}-${task.occurrence_on}`,
      when: clock(task.due_at),
      label: task.title,
      color: task.color || '',
      done: task.done,
      event: null,
      rotation: null,
      task,
    }))

  const timedAndTasks = [...timed, ...tasks].sort((a, b) => a.when.localeCompare(b.when))
  return [...rotations, ...allDay, ...timedAndTasks]
})

function open(row: AgendaRow) {
  if (row.event) emit('openEvent', row.event)
  else if (row.rotation) emit('openRotation', row.rotation)
  else if (row.task) emit('openTask', row.task)
}
</script>

<template>
  <q-list v-if="rows.length" bordered separator class="rounded-borders">
    <q-item v-for="row in rows" :key="row.key" clickable @click="open(row)">
      <q-item-section side class="agenda-when" :style="row.color ? { color: row.color } : undefined">
        {{ row.when }}
      </q-item-section>
      <q-item-section>
        <q-item-label :class="{ 'task-done': row.done }">{{ row.label }}</q-item-label>
      </q-item-section>
    </q-item>
  </q-list>
  <p v-else class="text-grey-7">Rien de prévu ce jour.</p>
</template>
