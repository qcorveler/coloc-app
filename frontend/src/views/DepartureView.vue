<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useAuth } from '../composables/useAuth'
import { ApiError } from '../lib/api'
import {
  fetchDeparture,
  removeMember,
  type Departure,
  type DepartureRotation,
} from '../lib/colocs'
import { entryPath } from '../lib/lastColoc'

type TourChoice = {
  action: 'replace' | 'remove'
  userId: number | null
}

const route = useRoute()
const router = useRouter()
const { user } = useAuth()
const departure = ref<Departure | null>(null)
const choices = ref<Record<number, TourChoice>>({})
const returnedBorrowIds = ref<number[]>([])
const returnedLoanIds = ref<number[]>([])
const errors = ref<string[]>([])
const loading = ref(true)
const submitting = ref(false)

const leavingSelf = computed(() => user.value != null && departure.value?.user.id === user.value.id)
const heading = computed(() => {
  if (!departure.value) return 'Passation'
  return leavingSelf.value ? 'Quitter la coloc' : `Retirer ${departure.value.user.first_name}`
})
const intro = computed(() => {
  if (!departure.value) return ''
  return leavingSelf.value
    ? 'Confirme la passation avant de quitter la coloc.'
    : `Confirme la passation avant de retirer ${departure.value.user.first_name}.`
})
const backTo = computed(() => {
  const colocId = String(route.params.id)
  if (leavingSelf.value) return `/colocs/${colocId}/modifier`
  return `/colocs/${colocId}/profil/${route.params.userId}`
})
const needsChoices = computed(() => {
  const data = departure.value
  if (!data) return false
  return data.rotations.length > 0 || data.borrowed.length > 0 || data.lent.length > 0
})
const ready = computed(() => {
  const data = departure.value
  if (!data) return false
  const toursReady = data.rotations.every((rotation) => {
    const choice = choices.value[rotation.id]
    if (!choice) return false
    if (choice.action === 'replace') return choice.userId != null
    return true
  })
  const borrowsReady = data.borrowed.every((loan) => returnedBorrowIds.value.includes(loan.id))
  const loansReady = data.lent.every((loan) => returnedLoanIds.value.includes(loan.id))
  return toursReady && borrowsReady && loansReady
})

watch(
  () => [route.params.id, route.params.userId],
  () => {
    void load()
  },
  { immediate: true },
)

function sameRoute(colocId: string, userId: string) {
  return colocId === String(route.params.id) && userId === String(route.params.userId)
}

async function load(keepErrors = false) {
  const colocId = String(route.params.id)
  const userId = String(route.params.userId)
  if (!keepErrors) {
    errors.value = []
    loading.value = true
  }
  try {
    const next = await fetchDeparture(colocId, userId)
    if (!sameRoute(colocId, userId)) return
    departure.value = next
    choices.value = {}
    returnedBorrowIds.value = []
    returnedLoanIds.value = []
  } catch (error) {
    if (!sameRoute(colocId, userId)) return
    departure.value = null
    errors.value = error instanceof ApiError ? error.errors : ['Impossible de charger la passation']
  } finally {
    if (sameRoute(colocId, userId)) loading.value = false
  }
}

function actionOptions(rotation: DepartureRotation) {
  const options = []
  if (rotation.candidates.length > 0) options.push({ label: 'Remplacer', value: 'replace' })
  options.push({ label: 'Retirer', value: 'remove' })
  return options
}

function candidateOptions(rotation: DepartureRotation) {
  return rotation.candidates.map((person) => ({
    label: `${person.first_name} ${person.last_name}`,
    value: person.id,
  }))
}

function setAction(id: number, action: string | number | null) {
  if (action !== 'replace' && action !== 'remove') return
  const current = choices.value[id]
  choices.value = {
    ...choices.value,
    [id]: { action, userId: action === 'replace' ? current?.userId ?? null : null },
  }
}

function setReplacement(id: number, userId: number | string | null) {
  const parsed = Number(userId)
  if (!Number.isInteger(parsed) || parsed <= 0) return
  const current = choices.value[id]
  if (current?.action !== 'replace') return
  choices.value = { ...choices.value, [id]: { action: 'replace', userId: parsed } }
}

function toggleId(list: number[], id: number, checked: boolean) {
  return checked ? [...list, id] : list.filter((item) => item !== id)
}

function toggleBorrow(id: number, checked: boolean | null) {
  returnedBorrowIds.value = toggleId(returnedBorrowIds.value, id, checked === true)
}

function toggleLoan(id: number, checked: boolean | null) {
  returnedLoanIds.value = toggleId(returnedLoanIds.value, id, checked === true)
}

function removeCaption(rotation: DepartureRotation) {
  if (rotation.sole_member) return 'Ce tour sera supprimé.'
  return 'Le tour continue sans cette personne.'
}

async function submit() {
  const data = departure.value
  if (!data || !ready.value || submitting.value) return
  submitting.value = true
  errors.value = []
  const colocId = String(route.params.id)
  const self = leavingSelf.value
  try {
    await removeMember(colocId, data.user.id, {
      rotations: data.rotations.map((rotation) => {
        const choice = choices.value[rotation.id]
        if (choice?.action === 'replace') {
          return { id: rotation.id, action: 'replace', user_id: choice.userId }
        }
        return { id: rotation.id, action: 'remove' }
      }),
      returned_borrow_ids: [...returnedBorrowIds.value],
      returned_loan_ids: [...returnedLoanIds.value],
    })
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Impossible de terminer la passation']
    if (error instanceof ApiError && error.status === 422) await load(true)
    submitting.value = false
    return
  }
  try {
    if (self && user.value) await router.push(await entryPath(user.value.id))
    else await router.push(`/colocs/${colocId}`)
  } catch {
    await router.push('/')
  }
}
</script>

<template>
  <q-page class="page">
    <div class="row items-center no-wrap q-mb-md">
      <q-btn flat round icon="arrow_back" aria-label="Retour" :to="backTo" />
      <h1 class="settings-heading">{{ heading }}</h1>
      <span class="toolbar-spacer" aria-hidden="true" />
    </div>
    <div v-if="loading" class="row justify-center q-pa-lg">
      <q-spinner color="primary" size="32px" />
    </div>
    <template v-else-if="departure">
      <p class="q-mt-none">{{ intro }}</p>

      <section class="q-mt-lg">
        <h2 class="text-subtitle1 q-my-sm">Événements</h2>
        <p v-if="departure.events.length === 0" class="muted q-my-none">Aucun événement à supprimer.</p>
        <template v-else>
          <p class="muted q-mb-sm">Ces événements seront supprimés : personne d’autre n’est prévenu.</p>
          <q-list>
            <q-item v-for="event in departure.events" :key="event.id" class="q-px-none">
              <q-item-section>{{ event.title }}</q-item-section>
            </q-item>
          </q-list>
        </template>
      </section>

      <section class="q-mt-lg">
        <h2 class="text-subtitle1 q-my-sm">Tours</h2>
        <p v-if="departure.rotations.length === 0" class="muted q-my-none">Aucun tour à modifier.</p>
        <div v-for="rotation in departure.rotations" :key="rotation.id" class="q-mb-md">
          <p class="q-mb-xs text-weight-medium">{{ rotation.title }}</p>
          <q-option-group
            :model-value="choices[rotation.id]?.action ?? null"
            :options="actionOptions(rotation)"
            color="primary"
            @update:model-value="setAction(rotation.id, $event)"
          />
          <q-select
            v-if="choices[rotation.id]?.action === 'replace'"
            class="q-mt-sm"
            :model-value="choices[rotation.id]?.userId ?? null"
            :options="candidateOptions(rotation)"
            emit-value
            map-options
            outlined
            label="Remplacer par"
            @update:model-value="setReplacement(rotation.id, $event)"
          />
          <p v-if="choices[rotation.id]?.action === 'remove'" class="muted q-mb-none">{{ removeCaption(rotation) }}</p>
          <p v-else-if="choices[rotation.id]?.action === 'replace'" class="muted q-mb-none">
            La personne choisie prend la même place dans le tour.
          </p>
        </div>
      </section>

      <section class="q-mt-lg">
        <h2 class="text-subtitle1 q-my-sm">Objets empruntés</h2>
        <p v-if="departure.borrowed.length === 0" class="muted q-my-none">Aucun emprunt en cours.</p>
        <div v-for="loan in departure.borrowed" :key="loan.id" class="q-mb-sm">
          <p class="q-mb-none">{{ loan.item_name }}</p>
          <q-checkbox
            :model-value="returnedBorrowIds.includes(loan.id)"
            :label="`Rendu à ${loan.owner_name}`"
            @update:model-value="toggleBorrow(loan.id, $event)"
          />
        </div>
      </section>

      <section class="q-mt-lg">
        <h2 class="text-subtitle1 q-my-sm">Objets prêtés</h2>
        <p v-if="departure.lent.length === 0" class="muted q-my-none">Aucun prêt en cours.</p>
        <div v-for="loan in departure.lent" :key="loan.id" class="q-mb-sm">
          <p class="q-mb-none">{{ loan.item_name }}</p>
          <q-checkbox
            :model-value="returnedLoanIds.includes(loan.id)"
            :label="`Rendu par ${loan.borrower_name}`"
            @update:model-value="toggleLoan(loan.id, $event)"
          />
        </div>
      </section>

      <section class="q-mt-lg">
        <h2 class="text-subtitle1 q-my-sm">Objets</h2>
        <p v-if="departure.owned_items.length === 0" class="muted q-my-none">Aucun objet au catalogue.</p>
        <template v-else>
          <p class="muted q-mb-sm">Ces objets disparaîtront du prêt.</p>
          <q-list>
            <q-item v-for="item in departure.owned_items" :key="item.id" class="q-px-none">
              <q-item-section>{{ item.name }}</q-item-section>
            </q-item>
          </q-list>
        </template>
      </section>

      <p v-if="needsChoices && !ready" class="muted q-mt-lg q-mb-none">
        Coche chaque objet rendu et choisis quoi faire de chaque tour.
      </p>
      <q-btn
        color="negative"
        unelevated
        no-caps
        class="full-width q-mt-md"
        :label="heading"
        :disable="!ready || submitting"
        :loading="submitting"
        @click="submit"
      />
    </template>
    <q-banner v-if="errors.length" class="screen-error bg-negative text-white" rounded>
      <div v-for="(message, index) in errors" :key="index">{{ message }}</div>
    </q-banner>
  </q-page>
</template>
