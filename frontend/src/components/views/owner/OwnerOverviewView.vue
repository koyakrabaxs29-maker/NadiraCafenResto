<!-- [Oultra29] Ringkasan Owner - Editorial Layout -->
<script setup lang="ts">
import { computed } from 'vue'
import type { AppViewId } from '../../../config/roleNav'

const props = defineProps<{
  role: string
  orderCount: number
  apiStatusLabel: string
}>()

const emit = defineEmits<{
  (e: 'navigate', view: AppViewId): void
}>()

const isApiHealthy = computed(() =>
  props.apiStatusLabel.toUpperCase().includes('OK')
)

const formattedOrderCount = computed(() =>
  new Intl.NumberFormat('id-ID').format(props.orderCount)
)
</script>

<template>
  <section class="space-y-6">
    <!-- Header Editorial -->
    <div class="flex flex-wrap items-end justify-between gap-4 border-b border-stone-200 pb-4">
      <div class="space-y-1">
        <p class="text-[11px] font-semibold uppercase tracking-[0.18em] text-stone-500">
          Nadira Cafe &amp; Resto · {{ role }}
        </p>
        <h2 class="text-2xl font-semibold tracking-tight text-stone-900">
          Ringkasan Bisnis &amp; Operasional
        </h2>
      </div>

      <div
        class="inline-flex items-center gap-2 rounded-full border px-3 py-1 text-xs font-medium"
        :class="
          isApiHealthy
            ? 'border-emerald-200 bg-emerald-50/70 text-emerald-800'
            : 'border-amber-200 bg-amber-50/70 text-amber-800'
        "
      >
        <span
          class="h-2 w-2 rounded-full"
          :class="isApiHealthy ? 'bg-emerald-500' : 'bg-amber-500'"
        />
        <span>{{ apiStatusLabel }}</span>
      </div>
    </div>

    <!-- KPI Grid -->
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">Order Aktif / Terpantau</p>
        <p class="mt-2 text-3xl font-semibold tabular-nums text-stone-900">
          {{ formattedOrderCount }}
        </p>
        <p class="mt-2 text-xs text-stone-500">Sinkron dengan antrean sesi aktif</p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">Status Backend POS</p>
        <p class="mt-2 text-lg font-semibold text-stone-900">
          {{ isApiHealthy ? 'Terhubung' : 'Mode Fallback' }}
        </p>
        <p class="mt-2 text-xs text-stone-500">{{ apiStatusLabel }}</p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs flex flex-col justify-between">
        <div>
          <p class="text-xs font-medium text-stone-500">Pembukuan &amp; Kas</p>
          <p class="mt-2 text-sm font-medium text-stone-800">
            Rekonsiliasi transaksi &amp; arus kas harian
          </p>
        </div>
        <button
          type="button"
          class="mt-4 inline-flex w-fit items-center gap-1.5 border-b border-stone-900 pb-0.5 text-xs font-semibold text-stone-900 transition hover:border-stone-500 hover:text-stone-600"
          @click="emit('navigate', 'owner-ledger')"
        >
          Buka Pembukuan →
        </button>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs flex flex-col justify-between">
        <div>
          <p class="text-xs font-medium text-stone-500">Audit Refund</p>
          <p class="mt-2 text-sm font-medium text-stone-800">
            Peninjauan riwayat pembatalan &amp; retur
          </p>
        </div>
        <button
          type="button"
          class="mt-4 inline-flex w-fit items-center gap-1.5 border-b border-stone-900 pb-0.5 text-xs font-semibold text-stone-900 transition hover:border-stone-500 hover:text-stone-600"
          @click="emit('navigate', 'owner-refund-audit')"
        >
          Lihat Audit Refund →
        </button>
      </div>
    </div>

    <!-- Akses Cepat Operasional -->
    <div class="grid grid-cols-1 gap-4 md:grid-cols-2">
      <button
        type="button"
        class="group rounded-2xl border border-stone-200 bg-white p-5 text-left transition hover:border-stone-400"
        @click="emit('navigate', 'owner-menu')"
      >
        <div class="flex items-center justify-between">
          <span class="text-sm font-semibold text-stone-900">Katalog Menu</span>
          <span class="text-xs text-stone-400 transition group-hover:translate-x-0.5 group-hover:text-stone-700">→</span>
        </div>
        <p class="mt-1.5 text-xs text-stone-500">
          Kelola daftar menu Coffee, Resto, dan Pastry serta ketersediaan item.
        </p>
      </button>

      <button
        type="button"
        class="group rounded-2xl border border-stone-200 bg-white p-5 text-left transition hover:border-stone-400"
        @click="emit('navigate', 'owner-staff')"
      >
        <div class="flex items-center justify-between">
          <span class="text-sm font-semibold text-stone-900">Manajemen Staf &amp; Shift</span>
          <span class="text-xs text-stone-400 transition group-hover:translate-x-0.5 group-hover:text-stone-700">→</span>
        </div>
        <p class="mt-1.5 text-xs text-stone-500">
          Pantau pembagian shift Waiter, Kasir, Kitchen, dan Bar.
        </p>
      </button>
    </div>
  </section>
</template>