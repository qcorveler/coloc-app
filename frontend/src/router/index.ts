import { createRouter, createWebHistory } from 'vue-router'
import { useAuth } from '../composables/useAuth'
import { entryPath, rememberColocPath } from '../lib/lastColoc'
import { internalPath } from '../lib/redirect'

declare module 'vue-router' {
  interface RouteMeta {
    requiresAuth?: boolean
    guest?: boolean
  }
}

export const router = createRouter({
  history: createWebHistory(),
  routes: [
    {
      path: '/',
      component: () => import('../layouts/PlainLayout.vue'),
      children: [
        {
          path: '',
          component: () => import('../views/HomeView.vue'),
          meta: { requiresAuth: true },
        },
        {
          path: 'login',
          component: () => import('../views/LoginView.vue'),
          meta: { guest: true },
        },
        {
          path: 'signup',
          component: () => import('../views/SignupView.vue'),
          meta: { guest: true },
        },
        {
          path: 'mot-de-passe-oublie',
          component: () => import('../views/ForgotPasswordView.vue'),
        },
        {
          path: 'reinitialiser-mot-de-passe',
          component: () => import('../views/ResetPasswordView.vue'),
        },
        {
          path: 'colocs/nouvelle',
          component: () => import('../views/NewColocView.vue'),
          meta: { requiresAuth: true },
        },
        {
          path: 'colocs/:id/modifier',
          component: () => import('../views/EditColocView.vue'),
          meta: { requiresAuth: true },
        },
        {
          path: 'colocs/:id/depart/:userId',
          name: 'coloc-departure',
          component: () => import('../views/DepartureView.vue'),
          meta: { requiresAuth: true },
        },
        {
          path: 'rejoindre/:token',
          component: () => import('../views/JoinView.vue'),
          meta: { requiresAuth: true },
        },
      ],
    },
    {
      path: '/colocs/:id',
      component: () => import('../layouts/ColocShell.vue'),
      meta: { requiresAuth: true },
      children: [
        {
          path: '',
          name: 'coloc-home',
          component: () => import('../views/ColocView.vue'),
        },
        {
          path: 'planning',
          name: 'coloc-planning',
          component: () => import('../views/PlanningView.vue'),
        },
        {
          path: 'prets',
          component: () => import('../views/LendingShell.vue'),
          children: [
            {
              path: '',
              name: 'coloc-lending',
              component: () => import('../views/LendingView.vue'),
            },
            {
              path: ':folderId',
              name: 'coloc-lending-folder',
              component: () => import('../views/LendingView.vue'),
            },
          ],
        },
        {
          path: 'notifications',
          name: 'coloc-notifications',
          component: () => import('../views/NotificationsView.vue'),
        },
        {
          path: 'profil/modifier',
          name: 'coloc-profile-edit',
          component: () => import('../views/ProfileEditView.vue'),
        },
        {
          path: 'profil/:userId',
          name: 'coloc-profile',
          component: () => import('../views/ProfileView.vue'),
        },
      ],
    },
  ],
})

router.beforeEach(async (to) => {
  const { ensureLoaded, user } = useAuth()
  await ensureLoaded()

  if (to.meta.requiresAuth && !user.value) {
    return { path: '/login', query: { redirect: to.fullPath } }
  }

  if (to.meta.guest && user.value) {
    const redirect = internalPath(to.query.redirect)
    if (redirect) return redirect
    try {
      return await entryPath(user.value.id)
    } catch {
      return '/'
    }
  }
})

router.afterEach((to) => {
  const { user } = useAuth()
  if (!user.value) return
  if (to.name === 'coloc-home' || to.name === 'coloc-planning' || to.name === 'coloc-lending' || to.name === 'coloc-lending-folder') {
    rememberColocPath(user.value.id, to.path)
  }
})
