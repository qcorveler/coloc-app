<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { usePreparedPhoto } from '../../composables/usePreparedPhoto'
import type { ColocMember } from '../../lib/colocs'
import type { ItemFields } from '../../lib/lending'

const props = defineProps<{
  members: ColocMember[]
  name?: string
  description?: string
  folderId?: number | null
  ownerId?: number | 'common' | null
  photoUrl?: string | null
  submitLabel: string
  submitting: boolean
}>()

const emit = defineEmits<{
  submit: [payload: ItemFields]
}>()

const name = ref(props.name ?? '')
const description = ref(props.description ?? '')
const folderId = ref<number | null>(props.folderId ?? null)
const ownerId = ref<number | 'common' | null>(props.ownerId ?? null)
const { file: photo, objectUrl, preparing, pick, reset } = usePreparedPhoto()

const memberOptions = computed(() => [
  { label: 'Commun', value: 'common' as const },
  ...props.members.map((member) => ({
    label: `${member.first_name} ${member.last_name}`,
    value: member.id,
  })),
])
const previewUrl = computed(() => objectUrl.value ?? props.photoUrl ?? null)

watch(
  () => [props.name, props.description, props.folderId, props.ownerId, props.photoUrl],
  () => {
    name.value = props.name ?? ''
    description.value = props.description ?? ''
    folderId.value = props.folderId ?? null
    ownerId.value = props.ownerId ?? null
    reset()
  },
)

function requiredRule(value: string | number | null | undefined) {
  return (value !== null && value !== undefined && String(value).trim() !== '') || 'Champ requis'
}

function onPhoto(file: File | File[] | null) {
  void pick(file instanceof File ? file : null)
}

function onSubmit() {
  if (preparing.value) return
  emit('submit', {
    name: name.value,
    description: description.value,
    folder_id: folderId.value,
    owner_id: ownerId.value,
    photo: photo.value,
  })
}
</script>

<template>
  <q-form class="column q-gutter-md" @submit.prevent="onSubmit">
    <img v-if="previewUrl" :src="previewUrl" alt="" class="lend-preview" />
    <q-file
      :model-value="photo"
      label="Photo"
      hint="Optionnelle"
      outlined
      accept="image/jpeg,image/png,image/webp"
      @update:model-value="onPhoto"
    >
      <template #prepend>
        <q-icon name="photo_camera" />
      </template>
    </q-file>
    <q-input v-model="name" label="Nom" outlined maxlength="80" lazy-rules :rules="[requiredRule]" />
    <q-input
      v-model="description"
      type="textarea"
      label="Description"
      outlined
      autogrow
      maxlength="500"
      lazy-rules
      :rules="[requiredRule]"
    />
    <q-select
      v-model="ownerId"
      :options="memberOptions"
      emit-value
      map-options
      label="Propriétaire"
      outlined
      lazy-rules
      :rules="[requiredRule]"
    />
    <q-btn type="submit" color="primary" unelevated no-caps :label="submitLabel" :loading="submitting || preparing" :disable="preparing" />
  </q-form>
</template>

<style scoped>
.lend-preview {
  display: block;
  width: 100%;
  max-height: 180px;
  aspect-ratio: 4 / 3;
  object-fit: cover;
  border-radius: 12px;
}
</style>
