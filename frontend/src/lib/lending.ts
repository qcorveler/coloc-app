import { api } from './api'
import type { ColocMember } from './colocs'

export type LendingFolder = {
  id: number
  name: string
  parent_id: number | null
  system: boolean
  position: number
  created_by_id: number | null
}

export type LendingPerson = {
  id: number | null
  first_name: string
  avatar_url: string | null
}

export type LendingLoan = {
  id: number
  status: string
  borrower: LendingPerson
}

export type LendingRequestSummary = {
  id: number
  status: string
  message: string | null
}

export type PendingRequest = LendingRequestSummary & {
  requester: LendingPerson
}

export type LendingItem = {
  id: number
  name: string
  description: string
  photo_url: string | null
  folder_id: number
  owner: LendingPerson
  loan: LendingLoan | null
  my_request: LendingRequestSummary | null
  pending_requests: PendingRequest[]
}

export type BorrowRequest = {
  id: number
  status: string
  message: string | null
  item_id: number
  item_name: string
  requester: LendingPerson
  owner: LendingPerson
}

export type LendingPage = {
  folders: LendingFolder[]
  members: ColocMember[]
  items: LendingItem[]
  incoming_requests: BorrowRequest[]
  outgoing_requests: BorrowRequest[]
}

export type ItemFields = {
  name: string
  description: string
  folder_id: number | null
  owner_id: number | 'common' | null
  photo: File | null
}

export type RequestStatus = 'accepted' | 'declined' | 'returned'

export async function fetchLending(colocId: string) {
  return api<LendingPage>(`/api/colocs/${colocId}/lending`)
}

export async function createFolder(colocId: string, name: string, parentId: number | null) {
  const body: { name: string; parent_id?: number } = { name }
  if (parentId != null) body.parent_id = parentId
  const data = await api<{ folder: LendingFolder }>(`/api/colocs/${colocId}/lending_folders`, {
    method: 'POST',
    body: JSON.stringify(body),
  })
  return data.folder
}

export async function updateFolder(colocId: string, folderId: number, name: string) {
  const data = await api<{ folder: LendingFolder }>(`/api/colocs/${colocId}/lending_folders/${folderId}`, {
    method: 'PATCH',
    body: JSON.stringify({ name }),
  })
  return data.folder
}

export async function deleteFolder(colocId: string, folderId: number, purge = false) {
  const query = purge ? '?purge=true' : ''
  await api<void>(`/api/colocs/${colocId}/lending_folders/${folderId}${query}`, { method: 'DELETE' })
}

export async function createItem(colocId: string, fields: ItemFields) {
  const data = await api<{ item: LendingItem }>(`/api/colocs/${colocId}/lending_items`, {
    method: 'POST',
    body: itemForm(fields),
    headers: requestedWith(),
  })
  return data.item
}

export async function updateItem(colocId: string, itemId: number, fields: ItemFields) {
  const path = `/api/colocs/${colocId}/lending_items/${itemId}`
  const data = fields.photo
    ? await api<{ item: LendingItem }>(path, { method: 'PATCH', body: itemForm(fields), headers: requestedWith() })
    : await api<{ item: LendingItem }>(path, { method: 'PATCH', body: JSON.stringify(itemJson(fields)) })
  return data.item
}

export async function deleteItem(colocId: string, itemId: number) {
  await api<void>(`/api/colocs/${colocId}/lending_items/${itemId}`, { method: 'DELETE' })
}

export async function requestItem(colocId: string, itemId: number, message: string) {
  const data = await api<{ borrow_request: BorrowRequest }>(`/api/colocs/${colocId}/borrow_requests`, {
    method: 'POST',
    body: JSON.stringify({ lending_item_id: itemId, message }),
  })
  return data.borrow_request
}

export async function respondToRequest(colocId: string, requestId: number, status: RequestStatus) {
  const data = await api<{ borrow_request: BorrowRequest }>(`/api/colocs/${colocId}/borrow_requests/${requestId}`, {
    method: 'PATCH',
    body: JSON.stringify({ status }),
  })
  return data.borrow_request
}

function itemJson(fields: ItemFields) {
  return {
    name: fields.name,
    description: fields.description,
    folder_id: fields.folder_id,
    owner_id: fields.owner_id,
  }
}

function itemForm(fields: ItemFields) {
  const form = new FormData()
  form.set('name', fields.name)
  form.set('description', fields.description)
  form.set('folder_id', String(fields.folder_id ?? ''))
  form.set('owner_id', String(fields.owner_id ?? ''))
  if (fields.photo) form.set('photo', fields.photo)
  return form
}

function requestedWith() {
  const headers = new Headers()
  headers.set('X-Requested-With', 'XMLHttpRequest')
  return headers
}
