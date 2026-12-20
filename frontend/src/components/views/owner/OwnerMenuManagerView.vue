<!-- [Oultra29] Manajemen Menu Owner -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t, locale } = useI18n()
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="rounded-xl border border-stone-300 bg-white p-5 space-y-3">
    <div class="text-xs uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
    <h2 class="text-lg font-semibold text-stone-900">{{ t('menuView.title') }}</h2>
    <p class="text-sm text-stone-600">
      {{ t('menuView.subtitle') }}
    </p>
  </section>
</template>