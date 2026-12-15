import { onBeforeUnmount, ref } from 'vue'
import { Notify } from 'quasar'
import { ImagePrepareError, PHOTO_MAX_EDGE, prepareImage } from '../lib/images'

export function usePreparedPhoto(maxEdge = PHOTO_MAX_EDGE) {
  const file = ref<File | null>(null)
  const objectUrl = ref<string | null>(null)
  const preparing = ref(false)
  let request = 0

  function clearUrl() {
    if (!objectUrl.value) return
    URL.revokeObjectURL(objectUrl.value)
    objectUrl.value = null
  }

  function reset() {
    request += 1
    preparing.value = false
    file.value = null
    clearUrl()
  }

  async function pick(next: File | null) {
    const id = ++request
    clearUrl()
    file.value = null
    if (!next) return false

    preparing.value = true
    try {
      const prepared = await prepareImage(next, maxEdge)
      if (id !== request) return false
      file.value = prepared
      objectUrl.value = URL.createObjectURL(prepared)
      return true
    } catch (error) {
      if (id !== request) return false
      const message = error instanceof ImagePrepareError ? error.message : 'Impossible de lire cette photo'
      Notify.create({ message })
      return false
    } finally {
      if (id === request) preparing.value = false
    }
  }

  onBeforeUnmount(reset)

  return { file, objectUrl, preparing, pick, reset }
}
