import { api } from './api'

export function requestPasswordReset(email: string) {
  return api<{ message: string }>('/api/password', {
    method: 'POST',
    body: JSON.stringify({ email }),
  })
}

export function resetPassword(token: string, password: string, passwordConfirmation: string) {
  return api<void>('/api/password', {
    method: 'PUT',
    body: JSON.stringify({
      token,
      password,
      password_confirmation: passwordConfirmation,
    }),
  })
}
