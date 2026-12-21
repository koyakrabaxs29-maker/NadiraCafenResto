<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t, locale } = useI18n()
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="space-y-6">
    <!-- [Oultra29] Banner Editorial Manajemen Staf -->
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-linear-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-2">
        <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
          Nadira Cafe &amp; Resto · {{ role }}
        </p>
        <h2 class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]">
          {{ t('staffView.title') }}
        </h2>
        <div class="mt-1 h-0.5 w-16 rounded-full bg-[#C99A6B]" />
      </div>
    </div>

    <!-- Ringkasan Akun & Shift Aktif -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs space-y-4">
      <div class="rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] px-4 py-3 text-xs">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <span class="font-mono font-bold text-[#6E492B]">AKUN SHIFT ({{ role }}):</span>
          <div class="flex flex-wrap gap-1.5">
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Raka · WAITER (T-01..T-15)</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Nadia · WAITER (T-16..T-30)</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">{{ t('ledger.cashierShiftBadge') }}</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Sari · KITCHEN (Dapur)</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Aldi · BAR (Bar)</span>
          </div>
        </div>
      </div>

      <div class="space-y-1">
        <div class="text-xs font-semibold uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
        <p class="text-sm text-stone-600">
          {{ t('staffView.subtitle') }}
        </p>
      </div>
    </div>
  </section>
</template>