<script setup lang="ts">
import { computed, ref } from 'vue'
import { ApiError } from '../../lib/api'
import { saveTask, type CalendarTask, type Recurrence, type TaskInput } from '../../lib/calendar'
import {
  WEEKDAY_OPTIONS,
  alignToWeekday,
  clock,
  dayDelta,
  isoWeekday,
  parisDate,
} from '../../lib/dates'

const props = defineProps<{
  colocId: string
  task: CalendarTask | null
  initialDate: string
}>()

const emit = defineEmits<{
  saved: []
  cancel: []
}>()

const initial = buildInitial()
const title = ref(initial.title)
const notes = ref(initial.notes)
const dueDate = ref(initial.dueDate)
const dueTime = ref(initial.dueTime)
const recurrence = ref<Recurrence>(initial.recurrence)
const weekdays = ref<number[]>(initial.weekdays)
const untilOn = ref(initial.untilOn)
const notify = ref(initial.notify)
const errors = ref<string[]>([])
const submitting = ref(false)

const heading = computed(() => {
  if (!props.task) return 'Nouvelle tâche'
  return props.task.recurring ? 'Modifier la série' : 'Modifier la tâche'
})

const recurrenceOptions: { label: string; value: Recurrence }[] = [
  { label: 'Aucune', value: 'none' },
  { label: 'Chaque jour', value: 'daily' },
  { label: 'Chaque semaine', value: 'weekly' },
  { label: 'Toutes les 2 semaines', value: 'biweekly' },
  { label: 'Chaque mois', value: 'monthly' },
]

function buildInitial() {
  const task = props.task
  if (!task) {
    return {
      title: '',
      notes: '',
      dueDate: props.initialDate,
      dueTime: '18:00',
      recurrence: 'none' as Recurrence,
      weekdays: [] as number[],
      untilOn: '',
      notify: true,
    }
  }
  return {
    title: task.series_title,
    notes: task.series_notes ?? '',
    dueDate: parisDate(task.series_due_at),
    dueTime: clock(task.series_due_at) || '18:00',
    recurrence: task.recurrence,
    weekdays: [...task.weekdays],
    untilOn: task.until_on ?? '',
    notify: !task.muted,
  }
}

function requiredRule(value: string | null | undefined) {
  return !!value || 'Champ requis'
}

function spansWeeks(value: Recurrence) {
  return value === 'weekly' || value === 'biweekly'
}

function toggleWeekday(day: number) {
  const next = weekdays.value.includes(day)
    ? weekdays.value.filter((value) => value !== day)
    : [...weekdays.value, day].sort((a, b) => a - b)
  weekdays.value = next
  if (spansWeeks(recurrence.value)) shiftToWeekdays(next)
}

function onRecurrenceChange(value: Recurrence) {
  recurrence.value = value
  if (spansWeeks(value) && weekdays.value.length === 0) {
    weekdays.value = [isoWeekday(dueDate.value)]
  }
  if (spansWeeks(value)) shiftToWeekdays(weekdays.value)
}

function shiftToWeekdays(days: number[]) {
  const aligned = alignToWeekday(dueDate.value, days)
  if (dayDelta(dueDate.value, aligned) === 0) return
  dueDate.value = aligned
}

async function submit() {
  submitting.value = true
  errors.value = []
  let date = dueDate.value
  let days = [...weekdays.value]
  if (spansWeeks(recurrence.value)) {
    if (days.length === 0) days = [isoWeekday(date)]
    date = alignToWeekday(date, days)
    dueDate.value = date
    weekdays.value = days
  }

  const fields: TaskInput = {
    title: title.value,
    notes: notes.value,
    due_at: `${date}T${dueTime.value}`,
    recurrence: recurrence.value,
    weekdays: spansWeeks(recurrence.value) ? days : [],
    until_on: recurrence.value !== 'none' && untilOn.value ? untilOn.value : null,
    notify: notify.value,
  }

  try {
    await saveTask(props.colocId, props.task?.id ?? null, fields)
    emit('saved')
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Impossible d’enregistrer la tâche']
    submitting.value = false
  }
}
</script>

<template>
  <q-form class="column q-gutter-md" @submit.prevent="submit">
    <h2 class="text-h6 q-my-none">{{ heading }}</h2>
    <q-input v-model="title" label="Titre" outlined maxlength="80" lazy-rules :rules="[requiredRule]" />
    <q-input v-model="dueDate" type="date" label="Date" outlined lazy-rules :rules="[requiredRule]" />
    <q-input v-model="dueTime" type="time" label="Heure" outlined lazy-rules :rules="[requiredRule]" />
    <q-select
      v-model="recurrence"
      label="Répétition"
      outlined
      emit-value
      map-options
      :options="recurrenceOptions"
      @update:model-value="onRecurrenceChange"
    />
    <div v-if="recurrence === 'weekly' || recurrence === 'biweekly'" class="row q-gutter-xs">
      <q-btn
        v-for="day in WEEKDAY_OPTIONS"
        :key="day.value"
        dense
        no-caps
        color="primary"
        :unelevated="weekdays.includes(day.value)"
        :outline="!weekdays.includes(day.value)"
        :label="day.label"
        @click="toggleWeekday(day.value)"
      />
    </div>
    <q-input v-if="recurrence !== 'none'" v-model="untilOn" type="date" label="Jusqu’au" outlined />
    <q-toggle v-model="notify" label="Me notifier" />
    <q-input v-model="notes" type="textarea" label="Notes" outlined autogrow maxlength="2000" />
    <q-banner v-if="errors.length" class="bg-negative text-white" rounded>
      <div v-for="(message, index) in errors" :key="index">{{ message }}</div>
    </q-banner>
    <q-btn type="submit" color="primary" unelevated no-caps label="Enregistrer" :loading="submitting" />
    <q-btn outline no-caps color="primary" label="Annuler" @click="emit('cancel')" />
  </q-form>
</template>
