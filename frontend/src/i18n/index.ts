// [Oultra29] Konfigurasi vue-i18n dengan fallback localStorage & bahasa browser
import { createI18n } from 'vue-i18n'
import id from '../locales/id.json'
import en from '../locales/en.json'

export type SupportedLocale = 'id' | 'en'

const STORAGE_KEY = 'nadira_locale'

export function resolveInitialLocale(): SupportedLocale {
  if (typeof window !== 'undefined') {
    const saved = window.localStorage.getItem(STORAGE_KEY)
    if (saved === 'id' || saved === 'en') {
      return saved
    }
    const browserLang = (window.navigator.language || '').toLowerCase()
    if (browserLang.startsWith('en')) {
      return 'en'
    }
  }
  return 'id'
}

export const i18n = createI18n({
  legacy: false,
  locale: resolveInitialLocale(),
  fallbackLocale: 'id',
  messages: {
    id,
    en,
  },
})

export function setAppLocale(locale: SupportedLocale): void {
  i18n.global.locale.value = locale
  if (typeof window !== 'undefined') {
    window.localStorage.setItem(STORAGE_KEY, locale)
    document.documentElement.lang = locale
  }
}