<!-- [Oultra29] Ringkasan Owner -->
<script setup lang="ts">
import type { AppViewId } from '../../../config/roleNav'

defineProps<{
  role: string
  orderCount: number
  apiStatusLabel: string
}>()

const emit = defineEmits<{
  (e: 'navigate', view: AppViewId): void
}>()
</script>

<template>
  <section class="space-y-4">
    <div class="rounded-xl border border-stone-300 bg-white p-5 flex flex-wrap items-center justify-between gap-3">
      <div>
        <div class="text-xs uppercase tracking-wider text-stone-500">Workspace Owner · {{ role }}</div>
        <h2 class="text-xl font-semibold text-stone-900">Ringkasan Bisnis & Operasional</h2>
      </div>
      <span class="rounded-full bg-stone-100 px-3 py-1 text-xs font-medium text-stone-700">
        {{ apiStatusLabel }}
      </span>
    </div>

    <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
      <div class="rounded-xl border border-stone-200 bg-white p-4">
        <div class="text-xs text-stone-500">Order Aktif / Terpantau</div>
        <div class="mt-1 text-2xl font-bold text-stone-900">{{ orderCount }}</div>
      </div>
      <div class="rounded-xl border border-stone-200 bg-white p-4">
        <div class="text-xs text-stone-500">Pembukuan & Rekonsiliasi</div>
        <button
          type="button"
          class="mt-2 rounded-lg bg-stone-900 px-3 py-1.5 text-xs font-medium text-white hover:bg-stone-800"
          @click="emit('navigate', 'owner-ledger')"
        >
          Buka Pembukuan
        </button>
      </div>
      <div class="rounded-xl border border-stone-200 bg-white p-4">
        <div class="text-xs text-stone-500">Katalog & SDM</div>
        <div class="mt-2 flex gap-2">
          <button
            type="button"
            class="rounded-lg border border-stone-300 px-3 py-1.5 text-xs font-medium text-stone-800 hover:bg-stone-50"
            @click="emit('navigate', 'owner-menu')"
          >
            Menu
          </button>
          <button
            type="button"
            class="rounded-lg border border-stone-300 px-3 py-1.5 text-xs font-medium text-stone-800 hover:bg-stone-50"
            @click="emit('navigate', 'owner-staff')"
          >
            Staf
          </button>
        </div>
      </div>
    </div>
  </section>
</template>