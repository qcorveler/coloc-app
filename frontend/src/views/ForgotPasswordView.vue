<script setup lang="ts">
import { ref } from 'vue'
import { ApiError } from '../lib/api'
import { requestPasswordReset } from '../lib/password'

const email = ref('')
const message = ref('')
const errors = ref<string[]>([])
const submitting = ref(false)

function requiredRule(value: string | null | undefined) {
  return !!value || 'Champ requis'
}

async function onSubmit() {
  errors.value = []
  submitting.value = true
  try {
    const result = await requestPasswordReset(email.value)
    message.value = result.message
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Une erreur est survenue']
  } finally {
    submitting.value = false
  }
}
</script>

<template>
  <q-page class="page">
    <h1 class="text-h4 q-mt-md q-mb-sm">Mot de passe oublié</h1>
    <p v-if="message" class="q-mb-lg">{{ message }}</p>
    <q-form v-else class="column q-gutter-md" @submit.prevent="onSubmit">
      <p class="q-my-none">Indique l’adresse du compte. Si elle est enregistrée, tu recevras un lien pour choisir un nouveau mot de passe.</p>
      <q-input
        v-model="email"
        type="email"
        label="Email"
        outlined
        autocomplete="email"
        lazy-rules
        :rules="[requiredRule]"
      />
      <q-banner v-if="errors.length" class="bg-negative text-white" rounded>
        <div v-for="(errorMessage, index) in errors" :key="index">{{ errorMessage }}</div>
      </q-banner>
      <q-btn type="submit" color="primary" unelevated no-caps label="Envoyer le lien" :loading="submitting" />
    </q-form>
    <p class="q-mt-lg">
      <RouterLink class="text-primary" to="/login">Retour à la connexion</RouterLink>
    </p>
  </q-page>
</template>
