<script setup lang="ts">
import { onMounted, ref } from 'vue'
import { useRoute } from 'vue-router'
import { ApiError } from '../lib/api'
import { completeTask, fetchTaskInbox, uncompleteTask, type InboxTask } from '../lib/calendar'
import { fetchColoc, initial, type Coloc } from '../lib/colocs'
import { clock } from '../lib/dates'

const route = useRoute()
const coloc = ref<Coloc | null>(null)
const inbox = ref<InboxTask[]>([])
const errors = ref<string[]>([])
const loading = ref(true)
const savingId = ref<string | null>(null)

onMounted(load)

async function load() {
  loading.value = true
  errors.value = []
  try {
    const id = String(route.params.id)
    coloc.value = await fetchColoc(id)
    inbox.value = await fetchTaskInbox(id)
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Impossible de charger la coloc']
  } finally {
    loading.value = false
  }
}

async function toggleInbox(task: InboxTask) {
  const key = `${task.id}-${task.occurrence_on}`
  savingId.value = key
  errors.value = []
  try {
    const id = String(route.params.id)
    if (task.done) await uncompleteTask(id, task.id, task.occurrence_on)
    else await completeTask(id, task.id, task.occurrence_on)
    inbox.value = await fetchTaskInbox(id)
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Impossible de modifier la tâche']
  } finally {
    savingId.value = null
  }
}

function inboxCaption(task: InboxTask) {
  const when = task.overdue ? `En retard · ${clock(task.due_at)}` : clock(task.due_at)
  if (task.completed_by) return `${when} · Faite par ${task.completed_by.first_name}`
  return when
}

function memberCaption(count: number) {
  return count > 1 ? `${count} colocataires` : `${count} colocataire`
}
</script>

<template>
  <q-page class="page">
    <div v-if="loading" class="row justify-center q-pa-lg">
      <q-spinner color="primary" size="32px" />
    </div>
    <template v-else-if="coloc">
      <q-img v-if="coloc.photo_url" :src="coloc.photo_url" :alt="coloc.name" :ratio="16 / 9" class="rounded-borders" />
      <div v-else class="banner-fallback">{{ initial(coloc.name) }}</div>
      <h1 class="text-h5 q-mt-md q-mb-sm">{{ coloc.name }}</h1>
      <section v-if="inbox.length" class="q-mb-md">
        <h2 class="text-subtitle1 q-my-sm">À faire</h2>
        <q-list>
          <q-item v-for="task in inbox" :key="`${task.id}-${task.occurrence_on}`" class="q-px-none">
            <q-item-section side>
              <q-checkbox
                :model-value="task.done"
                :disable="savingId === `${task.id}-${task.occurrence_on}`"
                :aria-label="task.done ? 'Marquer comme à faire' : 'Marquer comme faite'"
                @update:model-value="toggleInbox(task)"
              />
            </q-item-section>
            <q-item-section>
              <q-item-label :class="{ 'task-done': task.done }">{{ task.title }}</q-item-label>
              <q-item-label caption>{{ inboxCaption(task) }}</q-item-label>
            </q-item-section>
          </q-item>
        </q-list>
      </section>
      <p class="muted">{{ coloc.address }}</p>
      <p class="q-my-md">{{ coloc.description || 'Pas encore de description.' }}</p>
      <p class="muted q-mb-sm">{{ memberCaption(coloc.members.length) }}</p>
      <q-list>
        <q-item
          v-for="member in coloc.members"
          :key="member.id"
          clickable
          class="q-px-none"
          :to="{ name: 'coloc-profile', params: { id: route.params.id, userId: member.id } }"
        >
          <q-item-section avatar>
            <q-avatar v-if="member.avatar_url" size="40px">
              <img :src="member.avatar_url" alt="" />
            </q-avatar>
            <q-avatar v-else color="primary" text-color="white" size="40px">
              {{ initial(member.first_name) }}
            </q-avatar>
          </q-item-section>
          <q-item-section>{{ member.first_name }} {{ member.last_name }}</q-item-section>
          <q-item-section v-if="member.color" side>
            <span class="color-dot" :style="{ background: member.color }" aria-hidden="true" />
          </q-item-section>
        </q-item>
      </q-list>
    </template>
    <q-banner v-if="errors.length" class="screen-error bg-negative text-white" rounded>
      <div v-for="(message, index) in errors" :key="index">{{ message }}</div>
    </q-banner>
  </q-page>
</template>
