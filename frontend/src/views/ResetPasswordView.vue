<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useAuth } from '../composables/useAuth'
import { ApiError } from '../lib/api'
import { resetPassword } from '../lib/password'

const route = useRoute()
const router = useRouter()
const { forgetUser } = useAuth()

const password = ref('')
const passwordConfirmation = ref('')
const errors = ref<string[]>([])
const submitting = ref(false)

const token = computed(() => {
  const value = route.query.token
  return typeof value === 'string' ? value : ''
})

function requiredRule(value: string | null | undefined) {
  return !!value || 'Champ requis'
}

function passwordRule(value: string | null | undefined) {
  return (value?.length ?? 0) >= 8 || '8 caractères minimum'
}

async function onSubmit() {
  errors.value = []
  if (password.value !== passwordConfirmation.value) {
    errors.value = ['Les mots de passe ne correspondent pas']
    return
  }
  submitting.value = true
  try {
    await resetPassword(token.value, password.value, passwordConfirmation.value)
    forgetUser()
    await router.push({ path: '/login', query: { reinitialise: '1' } })
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Une erreur est survenue']
  } finally {
    submitting.value = false
  }
}
</script>

<template>
  <q-page class="page">
    <h1 class="text-h4 q-mt-md q-mb-sm">Nouveau mot de passe</h1>
    <q-banner v-if="!token" class="bg-warning text-dark" rounded>
      Ce lien n’est plus valable.
    </q-banner>
    <q-form v-else class="column q-gutter-md" @submit.prevent="onSubmit">
      <q-input
        v-model="password"
        type="password"
        label="Mot de passe"
        outlined
        autocomplete="new-password"
        lazy-rules
        :rules="[requiredRule, passwordRule]"
      />
      <q-input
        v-model="passwordConfirmation"
        type="password"
        label="Confirmation"
        outlined
        autocomplete="new-password"
        lazy-rules
        :rules="[requiredRule, passwordRule]"
      />
      <q-banner v-if="errors.length" class="bg-negative text-white" rounded>
        <div v-for="(message, index) in errors" :key="index">{{ message }}</div>
      </q-banner>
      <q-btn type="submit" color="primary" unelevated no-caps label="Enregistrer" :loading="submitting" />
    </q-form>
    <p class="q-mt-lg">
      <RouterLink class="text-primary" to="/login">Retour à la connexion</RouterLink>
    </p>
  </q-page>
</template>
