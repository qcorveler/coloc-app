// Same ceilings as Images::Compress: shrink a heavy photo before upload
// so the API stores it instead of rejecting the 5 Mo limit.
export const TARGET_BYTES = 1.5 * 1024 * 1024
export const PHOTO_MAX_EDGE = 1600
export const AVATAR_MAX_EDGE = 800

const ACCEPTED = new Set([
  'image/jpeg',
  'image/jpg',
  'image/pjpeg',
  'image/png',
  'image/x-png',
  'image/webp',
])
const QUALITIES = [0.82, 0.7, 0.58, 0.46, 0.34]

export class ImagePrepareError extends Error {}

export async function prepareImage(file: File, maxEdge = PHOTO_MAX_EDGE) {
  if (!accepted(file)) {
    throw new ImagePrepareError('La photo doit être une image jpeg, png ou webp')
  }
  if (file.size <= TARGET_BYTES) return file

  try {
    const compressed = await compress(file, maxEdge)
    return compressed.size < file.size ? compressed : file
  } catch {
    return file
  }
}

function accepted(file: File) {
  if (ACCEPTED.has(file.type)) return true
  const extension = file.name.split('.').pop()?.toLowerCase()
  return extension === 'jpg' || extension === 'jpeg' || extension === 'png' || extension === 'webp'
}

async function compress(file: File, maxEdge: number) {
  const bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' })
  try {
    let best: Blob | null = null
    for (const edge of [maxEdge, Math.round(maxEdge * 0.75), Math.round(maxEdge / 2)]) {
      const canvas = draw(bitmap, edge)
      for (const quality of QUALITIES) {
        const blob = await canvasToBlob(canvas, quality)
        if (!best || blob.size < best.size) best = blob
        if (blob.size <= TARGET_BYTES) return toFile(blob, file.name)
      }
    }
    if (!best) return file
    return toFile(best, file.name)
  } finally {
    bitmap.close()
  }
}

function draw(bitmap: ImageBitmap, maxEdge: number) {
  const scale = Math.min(1, maxEdge / Math.max(bitmap.width, bitmap.height))
  const width = Math.max(1, Math.round(bitmap.width * scale))
  const height = Math.max(1, Math.round(bitmap.height * scale))
  const canvas = document.createElement('canvas')
  canvas.width = width
  canvas.height = height
  const context = canvas.getContext('2d')
  if (!context) throw new ImagePrepareError('Impossible de lire cette photo')
  context.fillStyle = '#ffffff'
  context.fillRect(0, 0, width, height)
  context.drawImage(bitmap, 0, 0, width, height)
  return canvas
}

function canvasToBlob(canvas: HTMLCanvasElement, quality: number) {
  return new Promise<Blob>((resolve, reject) => {
    canvas.toBlob((blob) => {
      if (blob) resolve(blob)
      else reject(new ImagePrepareError('Impossible de lire cette photo'))
    }, 'image/jpeg', quality)
  })
}

function toFile(blob: Blob, originalName: string) {
  const base = originalName.replace(/\.[^.]+$/, '') || 'photo'
  return new File([blob], `${base}.jpg`, { type: 'image/jpeg', lastModified: Date.now() })
}
