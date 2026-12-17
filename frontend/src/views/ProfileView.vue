<script setup lang="ts">
import { ref, watch } from 'vue'
import { useRoute } from 'vue-router'
import { useAuth } from '../composables/useAuth'
import { ApiError } from '../lib/api'
import { parseLocal } from '../lib/dates'
import MemberAvatar from '../components/MemberAvatar.vue'
import { fetchProfile, type Profile } from '../lib/profiles'

const route = useRoute()
const { user } = useAuth()
const profile = ref<Profile | null>(null)
const errors = ref<string[]>([])
const loading = ref(true)

watch(
  () => [route.params.id, route.params.userId],
  () => {
    void load()
  },
  { immediate: true },
)

async function load() {
  const colocId = String(route.params.id)
  const userId = String(route.params.userId)
  loading.value = true
  errors.value = []
  try {
    const next = await fetchProfile(colocId, userId)
    if (!sameRoute(colocId, userId)) return
    profile.value = next.profile
  } catch (error) {
    if (!sameRoute(colocId, userId)) return
    profile.value = null
    errors.value = error instanceof ApiError ? error.errors : ['Impossible de charger le profil']
  } finally {
    if (sameRoute(colocId, userId)) loading.value = false
  }
}

function sameRoute(colocId: string, userId: string) {
  return colocId === String(route.params.id) && userId === String(route.params.userId)
}

function formatDate(iso: string) {
  return new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' }).format(parseLocal(iso))
}

function displayPronouns(value: string) {
  return value.charAt(0).toUpperCase() + value.slice(1)
}
</script>

<template>
  <q-page class="page">
    <div v-if="loading" class="row justify-center q-pa-lg">
      <q-spinner color="primary" size="32px" />
    </div>
    <template v-else-if="profile">
      <div class="column items-center">
        <MemberAvatar
          class="text-h4"
          size="96px"
          :name="profile.first_name"
          :src="profile.avatar_url"
          :alt="profile.first_name"
          :color="profile.color"
        />
        <h1 class="text-h5 q-mt-md q-mb-none">{{ profile.first_name }} {{ profile.last_name }}</h1>
        <p v-if="profile.pronouns" class="muted q-mt-xs q-mb-none">{{ displayPronouns(profile.pronouns) }}</p>
        <span class="color-dot q-mt-sm" :style="{ background: profile.color }" aria-hidden="true" />
      </div>
      <p class="q-mt-lg q-mb-none" :class="{ muted: !profile.mood }">{{ profile.mood || 'Pas encore d’humeur.' }}</p>
      <p class="q-my-md" :class="{ muted: !profile.description }">{{ profile.description || 'Pas encore de description.' }}</p>
      <p class="muted q-mb-xs">Arrivée le {{ formatDate(profile.arrived_on) }}</p>
      <p class="muted q-my-none">Anniversaire le {{ formatDate(profile.date_of_birth) }}</p>
      <q-btn
        v-if="user && profile.id !== user.id"
        outline
        no-caps
        color="negative"
        class="full-width q-mt-xl"
        label="Retirer de la coloc"
        :to="{ name: 'coloc-departure', params: { id: route.params.id, userId: profile.id } }"
      />
    </template>
    <q-banner v-if="errors.length" class="screen-error bg-negative text-white" rounded>
      <div v-for="(message, index) in errors" :key="index">{{ message }}</div>
    </q-banner>
  </q-page>
</template>
