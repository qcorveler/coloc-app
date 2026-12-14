import type { InjectionKey, Ref } from 'vue'

export type LendingMenuItem = {
  icon: string
  label: string
  action: () => void
  color?: 'negative'
}

export type LendingChrome = {
  title: string
  back: (() => void) | null
  menu: LendingMenuItem[]
}

export const lendingChromeKey: InjectionKey<Ref<LendingChrome | null>> = Symbol('lendingChrome')
