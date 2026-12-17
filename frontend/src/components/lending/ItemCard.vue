<script setup lang="ts">
import { ref } from 'vue'
import type { LendingItem } from '../../lib/lending'

const props = defineProps<{
  item: LendingItem
  userId: number
  busy: boolean
}>()

const emit = defineEmits<{
  request: [message: string]
  borrow: []
  accept: [id: number]
  decline: [id: number]
  returned: [id: number]
  edit: []
  remove: []
}>()

const open = ref(false)
const message = ref('')

const mine = () => props.item.owner.id === props.userId
const common = () => props.item.owner.id == null
const borrowedByMe = () => props.item.loan?.borrower.id === props.userId

function ask() {
  emit('request', message.value.trim())
}

function edit() {
  open.value = false
  emit('edit')
}

function remove() {
  open.value = false
  emit('remove')
}
</script>

<template>
  <button type="button" class="lend-card" @click="open = true">
    <img v-if="item.photo_url" :src="item.photo_url" alt="" />
    <span v-else class="lend-card-fallback">{{ item.name.charAt(0).toUpperCase() }}</span>
    <span class="lend-card-body">
      <span class="lend-card-title">{{ item.name }}</span>
      <span class="muted">{{ item.owner.first_name }}</span>
      <span v-if="item.loan" class="muted">Prêté</span>
      <span v-else-if="item.my_request" class="muted">Demandé</span>
    </span>
  </button>

  <q-dialog v-model="open">
    <q-card class="lend-dialog">
      <q-img v-if="item.photo_url" :src="item.photo_url" :alt="item.name" :ratio="4 / 3" />
      <q-card-section>
        <div class="text-h6">{{ item.name }}</div>
        <div class="muted">{{ item.owner.first_name }}</div>
        <p class="q-mt-sm q-mb-none">{{ item.description }}</p>
      </q-card-section>
      <q-card-section v-if="item.loan" class="q-pt-none">
        <p class="q-mb-sm">Prêté à {{ item.loan.borrower.first_name }}</p>
        <q-btn
          v-if="mine() || borrowedByMe()"
          unelevated
          no-caps
          color="primary"
          label="Rendu"
          :loading="busy"
          @click="emit('returned', item.loan.id)"
        />
      </q-card-section>
      <q-card-section v-else-if="mine() && item.pending_requests.length" class="q-pt-none column q-gutter-sm">
        <div v-for="entry in item.pending_requests" :key="entry.id" class="column q-gutter-xs">
          <div>{{ entry.requester.first_name }} voudrait l'emprunter</div>
          <div v-if="entry.message" class="muted">{{ entry.message }}</div>
          <div class="row q-gutter-sm">
            <q-btn unelevated no-caps color="primary" label="Accepter" :loading="busy" @click="emit('accept', entry.id)" />
            <q-btn flat no-caps color="negative" label="Refuser" :disable="busy" @click="emit('decline', entry.id)" />
          </div>
        </div>
      </q-card-section>
      <q-card-section v-else-if="!mine() && item.my_request" class="q-pt-none">
        Demande envoyée
      </q-card-section>
      <q-card-section v-else-if="common()" class="q-pt-none">
        <q-btn unelevated no-caps color="primary" label="Emprunter" :loading="busy" @click="emit('borrow')" />
      </q-card-section>
      <q-card-section v-else-if="!mine()" class="q-pt-none column q-gutter-sm">
        <q-input v-model="message" type="textarea" label="Un mot (facultatif)" outlined autogrow maxlength="280" />
        <q-btn unelevated no-caps color="primary" label="Demander" :loading="busy" @click="ask" />
      </q-card-section>
      <q-card-actions v-if="mine() || common()" align="right">
        <q-btn flat no-caps label="Modifier" :disable="busy" @click="edit" />
        <q-btn flat no-caps color="negative" label="Supprimer" :disable="busy" @click="remove" />
      </q-card-actions>
    </q-card>
  </q-dialog>
</template>

<style scoped>
.lend-card {
  display: flex;
  flex-direction: column;
  padding: 0;
  border: 1px solid color-mix(in srgb, currentColor 16%, transparent);
  border-radius: 12px;
  background: transparent;
  color: inherit;
  text-align: left;
  cursor: pointer;
  overflow: hidden;
}

.lend-card img,
.lend-card-fallback {
  width: 100%;
  aspect-ratio: 1;
  object-fit: cover;
}

.lend-card-fallback {
  display: grid;
  place-items: center;
  background: color-mix(in srgb, var(--q-primary) 16%, transparent);
  color: var(--q-primary);
  font-size: 28px;
  font-weight: 600;
}

.lend-card-body {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 8px 10px 10px;
}

.lend-card-title {
  font-weight: 600;
}

.lend-dialog {
  width: min(100%, 420px);
  max-height: calc(100vh - 32px);
  overflow: auto;
}
</style>
