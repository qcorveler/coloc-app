<script setup lang="ts">
import { computed, inject, onMounted, onUnmounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { Notify } from 'quasar'
import ItemCard from '../components/lending/ItemCard.vue'
import ItemForm from '../components/lending/ItemForm.vue'
import { useAuth } from '../composables/useAuth'
import { ApiError } from '../lib/api'
import { confirm } from '../lib/confirm'
import { lendingChromeKey, type LendingMenuItem } from '../lib/lendingChrome'
import {
  createFolder,
  createItem,
  deleteFolder,
  deleteItem,
  fetchLending,
  requestItem,
  respondToRequest,
  updateFolder,
  updateItem,
  type ItemFields,
  type LendingFolder,
  type LendingItem,
  type LendingPage,
  type RequestStatus,
} from '../lib/lending'

const route = useRoute()
const router = useRouter()
const { user } = useAuth()
const chrome = inject(lendingChromeKey)
const colocId = computed(() => String(route.params.id))
const folderId = computed(() => {
  const raw = route.params.folderId
  if (typeof raw !== 'string' || raw === '') return null
  const id = Number(raw)
  return Number.isInteger(id) ? id : null
})
const page = ref<LendingPage | null>(null)
const errors = ref<string[]>([])
const loading = ref(true)
const busy = ref(false)

const folderOpen = ref(false)
const folderName = ref('')
const folderParentId = ref<number | null>(null)
const folderEditingId = ref<number | null>(null)
const folderSaving = ref(false)

const itemOpen = ref(false)
const editingItem = ref<LendingItem | null>(null)
const itemFormKey = ref(0)
const itemSaving = ref(false)

const folders = computed(() => page.value?.folders ?? [])
const members = computed(() => page.value?.members ?? [])
const items = computed(() => page.value?.items ?? [])
const pendingIncoming = computed(() => (page.value?.incoming_requests ?? []).filter((entry) => entry.status === 'pending'))
const roots = computed(() => folders.value.filter((folder) => folder.parent_id == null))
const currentFolder = computed(() => folders.value.find((folder) => folder.id === folderId.value) ?? null)
const childFolders = computed(() => (currentFolder.value ? childrenOf(currentFolder.value.id) : []))
const currentItems = computed(() => (currentFolder.value ? itemsIn(currentFolder.value.id) : []))
const userId = computed(() => user.value?.id ?? 0)
const folderTitle = computed(() => {
  if (folderEditingId.value) return 'Renommer le dossier'
  if (folderParentId.value) return 'Nouveau sous-dossier'
  return 'Nouveau dossier'
})

onMounted(load)

function childrenOf(parentId: number) {
  return folders.value.filter((folder) => folder.parent_id === parentId)
}

function itemsIn(folderId: number) {
  return items.value.filter((item) => item.folder_id === folderId)
}

function itemCount(folder: LendingFolder) {
  const nested = childrenOf(folder.id).reduce((sum, child) => sum + itemsIn(child.id).length, 0)
  return itemsIn(folder.id).length + nested
}

function owns(folder: LendingFolder) {
  if (folder.system) return false
  if (folder.created_by_id === userId.value) return true
  if (folder.created_by_id == null) return true
  return !members.value.some((member) => member.id === folder.created_by_id)
}

function canDelete(folder: LendingFolder) {
  return folder.system || owns(folder)
}

function enter(folder: LendingFolder) {
  void router.push(`/colocs/${colocId.value}/prets/${folder.id}`)
}

function goBack() {
  const parentId = currentFolder.value?.parent_id
  void router.push(parentId ? `/colocs/${colocId.value}/prets/${parentId}` : `/colocs/${colocId.value}/prets`)
}

function menuItems(): LendingMenuItem[] {
  const folder = currentFolder.value
  if (!folder) {
    return [
      { icon: 'create_new_folder', label: 'Nouveau dossier', action: () => openFolderDialog(null) },
    ]
  }
  const entries: LendingMenuItem[] = [
    { icon: 'add', label: 'Ajouter un objet', action: openCreateItem },
  ]
  if (folder.parent_id == null) {
    entries.push({ icon: 'create_new_folder', label: 'Ajouter un dossier', action: () => openFolderDialog(folder.id) })
  }
  if (owns(folder)) entries.push({ icon: 'edit', label: 'Renommer', action: () => openRename(folder) })
  if (canDelete(folder)) {
    entries.push({ icon: 'delete', label: 'Supprimer le dossier', action: () => removeFolder(folder), color: 'negative' })
  }
  return entries
}

function syncChrome() {
  if (!chrome) return
  chrome.value = {
    title: currentFolder.value?.name ?? '',
    back: currentFolder.value ? goBack : null,
    menu: menuItems(),
  }
}

async function load() {
  loading.value = true
  errors.value = []
  try {
    page.value = await fetchLending(colocId.value)
  } catch (error) {
    errors.value = error instanceof ApiError ? error.errors : ['Impossible de charger les prêts']
  } finally {
    loading.value = false
  }
}

async function refresh() {
  errors.value = []
  page.value = await fetchLending(colocId.value)
}

function openFolderDialog(parentId: number | null) {
  folderEditingId.value = null
  folderParentId.value = parentId
  folderName.value = ''
  folderOpen.value = true
}

function openRename(folder: LendingFolder) {
  folderEditingId.value = folder.id
  folderParentId.value = folder.parent_id
  folderName.value = folder.name
  folderOpen.value = true
}

function openCreateItem() {
  editingItem.value = null
  itemFormKey.value += 1
  itemOpen.value = true
}

function openEditItem(item: LendingItem) {
  editingItem.value = item
  itemFormKey.value += 1
  itemOpen.value = true
}

function requiredRule(value: string | null | undefined) {
  return !!value?.trim() || 'Champ requis'
}

function report(error: unknown, fallback: string) {
  errors.value = error instanceof ApiError ? error.errors : [fallback]
}

async function saveFolder() {
  folderSaving.value = true
  errors.value = []
  try {
    if (folderEditingId.value) {
      await updateFolder(colocId.value, folderEditingId.value, folderName.value.trim())
      Notify.create({ message: 'Dossier renommé' })
    } else {
      await createFolder(colocId.value, folderName.value.trim(), folderParentId.value)
      Notify.create({ message: 'Dossier ajouté' })
    }
    folderOpen.value = false
    await refresh()
  } catch (error) {
    report(error, 'Impossible d’enregistrer le dossier')
  } finally {
    folderSaving.value = false
  }
}

function containedItems(folder: LendingFolder) {
  const nested = childrenOf(folder.id).reduce((sum, child) => sum + itemsIn(child.id).length, 0)
  return itemsIn(folder.id).length + nested
}

function removalPrompt(folder: LendingFolder) {
  const items = containedItems(folder)
  const subfolders = childrenOf(folder.id).length
  if (items === 0 && subfolders === 0) {
    return { message: `Supprimer le dossier « ${folder.name} » ?`, purge: false, ok: 'Supprimer' }
  }
  const parts = []
  if (items > 0) parts.push(items > 1 ? `${items} objets` : '1 objet')
  if (subfolders > 0) parts.push(subfolders > 1 ? `${subfolders} sous-dossiers` : '1 sous-dossier')
  const ask = items > 0 ? 'Supprimer ces objets avec le dossier ?' : 'Supprimer ce contenu avec le dossier ?'
  return {
    message: `Le dossier « ${folder.name} » n'est pas vide : ${parts.join(' et ')}. ${ask}`,
    purge: true,
    ok: 'Supprimer les objets',
  }
}

async function removeFolder(folder: LendingFolder) {
  const prompt = removalPrompt(folder)
  const ok = await confirm(prompt.message, prompt.ok, 'negative')
  if (!ok) return
  busy.value = true
  errors.value = []
  try {
    await deleteFolder(colocId.value, folder.id, prompt.purge)
    Notify.create({ message: 'Dossier supprimé' })
    if (folderId.value === folder.id) {
      const parentId = folder.parent_id
      await router.push(parentId ? `/colocs/${colocId.value}/prets/${parentId}` : `/colocs/${colocId.value}/prets`)
    }
    await refresh()
  } catch (error) {
    report(error, 'Impossible de supprimer le dossier')
  } finally {
    busy.value = false
  }
}

async function saveItem(fields: ItemFields) {
  itemSaving.value = true
  errors.value = []
  try {
    if (editingItem.value) {
      await updateItem(colocId.value, editingItem.value.id, fields)
      Notify.create({ message: 'Objet modifié' })
    } else {
      await createItem(colocId.value, fields)
      Notify.create({ message: 'Objet ajouté' })
    }
    itemOpen.value = false
    await refresh()
  } catch (error) {
    report(error, 'Impossible d’enregistrer l’objet')
  } finally {
    itemSaving.value = false
  }
}

async function removeItem(item: LendingItem) {
  const ok = await confirm(`Supprimer « ${item.name} » ?`, 'Supprimer', 'negative')
  if (!ok) return
  busy.value = true
  errors.value = []
  try {
    await deleteItem(colocId.value, item.id)
    Notify.create({ message: 'Objet supprimé' })
    await refresh()
  } catch (error) {
    report(error, 'Impossible de supprimer l’objet')
  } finally {
    busy.value = false
  }
}

async function ask(item: LendingItem, message: string) {
  busy.value = true
  errors.value = []
  try {
    await requestItem(colocId.value, item.id, message)
    Notify.create({ message: 'Demande envoyée' })
    await refresh()
  } catch (error) {
    report(error, 'Impossible d’envoyer la demande')
  } finally {
    busy.value = false
  }
}

async function borrow(item: LendingItem) {
  busy.value = true
  errors.value = []
  try {
    await requestItem(colocId.value, item.id, '')
    Notify.create({ message: 'Objet emprunté' })
    await refresh()
  } catch (error) {
    report(error, 'Impossible d’emprunter cet objet')
  } finally {
    busy.value = false
  }
}

watch([currentFolder, folderId, userId], syncChrome, { immediate: true })

watch([loading, folderId, folders], () => {
  if (loading.value || folderId.value == null || errors.value.length) return
  if (!folders.value.some((folder) => folder.id === folderId.value)) {
    void router.replace(`/colocs/${colocId.value}/prets`)
  }
})

watch(folderId, () => {
  window.scrollTo(0, 0)
})

onUnmounted(() => {
  if (chrome) chrome.value = null
})

async function respond(id: number, status: RequestStatus, success: string) {
  busy.value = true
  errors.value = []
  try {
    await respondToRequest(colocId.value, id, status)
    Notify.create({ message: success })
    await refresh()
  } catch (error) {
    report(error, 'Impossible de répondre à la demande')
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <q-page class="page">
    <div v-if="loading || (page && folderId != null && !currentFolder)" class="row justify-center q-pa-lg">
      <q-spinner color="primary" size="32px" />
    </div>
    <p v-else-if="!page" class="muted q-mb-none">Les prêts n'ont pas pu être chargés.</p>
    <template v-else-if="currentFolder">
      <q-list v-if="childFolders.length" bordered separator class="rounded-borders q-mb-md">
        <q-item v-for="folder in childFolders" :key="folder.id" clickable @click="enter(folder)">
          <q-item-section avatar>
            <q-icon name="folder" color="primary" />
          </q-item-section>
          <q-item-section>{{ folder.name }}</q-item-section>
          <q-item-section side>
            <div class="row items-center no-wrap q-gutter-xs">
              <span class="muted">{{ itemsIn(folder.id).length }}</span>
              <q-icon name="chevron_right" />
            </div>
          </q-item-section>
        </q-item>
      </q-list>

      <div v-if="currentItems.length" class="lend-grid">
        <ItemCard
          v-for="item in currentItems"
          :key="item.id"
          :item="item"
          :user-id="userId"
          :busy="busy"
          @request="ask(item, $event)"
          @borrow="borrow(item)"
          @accept="respond($event, 'accepted', 'Prêt accepté')"
          @decline="respond($event, 'declined', 'Demande refusée')"
          @returned="respond($event, 'returned', 'Objet rendu')"
          @edit="openEditItem(item)"
          @remove="removeItem(item)"
        />
      </div>
      <p v-else-if="childFolders.length === 0" class="muted q-mb-none">Ce dossier est vide.</p>
    </template>
    <template v-else>
      <q-list v-if="pendingIncoming.length" bordered separator class="rounded-borders q-mb-md">
        <q-item-label header>Demandes reçues</q-item-label>
        <q-item v-for="entry in pendingIncoming" :key="entry.id">
          <q-item-section>
            <q-item-label>{{ entry.requester.first_name }} voudrait emprunter {{ entry.item_name }}</q-item-label>
            <q-item-label v-if="entry.message" caption>{{ entry.message }}</q-item-label>
          </q-item-section>
          <q-item-section side>
            <div class="column q-gutter-xs">
              <q-btn dense unelevated no-caps color="primary" label="Accepter" :loading="busy" @click="respond(entry.id, 'accepted', 'Prêt accepté')" />
              <q-btn dense flat no-caps color="negative" label="Refuser" :disable="busy" @click="respond(entry.id, 'declined', 'Demande refusée')" />
            </div>
          </q-item-section>
        </q-item>
      </q-list>

      <q-list v-if="roots.length" bordered separator class="rounded-borders">
        <q-item v-for="folder in roots" :key="folder.id" clickable @click="enter(folder)">
          <q-item-section avatar>
            <q-icon name="folder" color="primary" />
          </q-item-section>
          <q-item-section>{{ folder.name }}</q-item-section>
          <q-item-section side>
            <div class="row items-center no-wrap q-gutter-xs">
              <span class="muted">{{ itemCount(folder) }}</span>
              <q-icon name="chevron_right" />
            </div>
          </q-item-section>
        </q-item>
      </q-list>
      <p v-else class="muted q-mb-none">Aucun dossier.</p>
    </template>

    <q-banner v-if="errors.length" class="screen-error bg-negative text-white" rounded>
      <div v-for="(message, index) in errors" :key="index">{{ message }}</div>
    </q-banner>

    <q-dialog v-model="folderOpen">
      <q-card class="lend-dialog">
        <q-card-section>
          <div class="text-h6 q-mb-md">{{ folderTitle }}</div>
          <q-form class="column q-gutter-md" @submit.prevent="saveFolder">
            <q-input v-model="folderName" label="Nom" outlined maxlength="40" lazy-rules :rules="[requiredRule]" />
            <q-btn type="submit" color="primary" unelevated no-caps label="Enregistrer" :loading="folderSaving" />
          </q-form>
        </q-card-section>
      </q-card>
    </q-dialog>

    <q-dialog v-model="itemOpen">
      <q-card class="lend-dialog">
        <q-card-section>
          <div class="text-h6 q-mb-md">{{ editingItem ? 'Modifier l’objet' : 'Nouvel objet' }}</div>
          <ItemForm
            :key="itemFormKey"
            :members="members"
            :name="editingItem?.name"
            :description="editingItem?.description"
            :folder-id="editingItem?.folder_id ?? currentFolder?.id ?? null"
            :owner-id="editingItem ? (editingItem.owner.id ?? 'common') : (user?.id ?? null)"
            :photo-url="editingItem?.photo_url"
            :submit-label="editingItem ? 'Enregistrer' : 'Ajouter'"
            :submitting="itemSaving"
            @submit="saveItem"
          />
        </q-card-section>
      </q-card>
    </q-dialog>
  </q-page>
</template>

<style scoped>
.lend-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 12px;
}

.lend-dialog {
  width: min(100%, 420px);
  max-height: calc(100vh - 32px);
  overflow: auto;
}
</style>
