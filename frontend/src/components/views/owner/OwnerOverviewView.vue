<!-- [Oultra29] Ringkasan Owner - Editorial Cashflow & Operations -->
<script setup lang="ts">
import { computed, ref } from 'vue'
import type { AppViewId } from '../../../config/roleNav'

export interface CashflowSummaryItem {
  id: string
  time: string
  category: string
  description: string
  channel: string
  type: 'IN' | 'OUT'
  amount: number
}

const props = withDefaults(
  defineProps<{
    role: string
    orderCount: number
    apiStatusLabel: string
    cashInAmount?: number
    cashOutAmount?: number
    refundAmount?: number
    recentCashflows?: CashflowSummaryItem[]
  }>(),
  {
    cashInAmount: 4850000,
    cashOutAmount: 1420000,
    refundAmount: 135000,
    recentCashflows: () => [
      { id: 'CF-01', time: '15:42', category: 'Penjualan POS', description: 'Meja T-04 · Dine-in', channel: 'QRIS', type: 'IN', amount: 345000 },
      { id: 'CF-02', time: '14:18', category: 'Belanja Bahan', description: 'Biji kopi house blend & susu', channel: 'Transfer', type: 'OUT', amount: 680000 },
      { id: 'CF-03', time: '13:05', category: 'Penjualan POS', description: 'Meja T-11 · Resto & Pastry', channel: 'Tunai', type: 'IN', amount: 590000 },
      { id: 'CF-04', time: '11:50', category: 'Operasional', description: 'Kemasan take-away & gas dapur', channel: 'Kas Kecil', type: 'OUT', amount: 410000 },
      { id: 'CF-05', time: '10:20', category: 'Refund / Retur', description: 'Koreksi item pesanan #ORD-108', channel: 'POS Refund', type: 'OUT', amount: 135000 },
    ],
  }
)

const emit = defineEmits<{
  (e: 'navigate', view: AppViewId): void
}>()

const flowFilter = ref<'ALL' | 'IN' | 'OUT'>('ALL')

const isApiHealthy = computed(() =>
  props.apiStatusLabel.toUpperCase().includes('OK')
)

const netCashflow = computed(() => props.cashInAmount - props.cashOutAmount)

const outRatioPercent = computed(() => {
  if (props.cashInAmount <= 0) return 0
  return Math.min(100, Math.round((props.cashOutAmount / props.cashInAmount) * 100))
})

const filteredCashflows = computed(() => {
  if (flowFilter.value === 'ALL') return props.recentCashflows
  return props.recentCashflows.filter((item) => item.type === flowFilter.value)
})

function formatIdr(value: number): string {
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(value)
}

function formatNumber(value: number): string {
  return new Intl.NumberFormat('id-ID').format(value)
}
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

      <div class="flex items-center gap-2.5">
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
    </div>

    <!-- Rekap Uang Masuk, Keluar & Saldo Bersih -->
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">Uang Masuk (Hari Ini)</p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-emerald-800">
          {{ formatIdr(cashInAmount) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">
          {{ formatNumber(orderCount) }} order aktif / terpantau
        </p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">Uang Keluar (Hari Ini)</p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-rose-800">
          {{ formatIdr(cashOutAmount) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">
          Termasuk refund {{ formatIdr(refundAmount) }}
        </p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">Saldo Bersih Kas</p>
        <p
          class="mt-2 text-2xl font-semibold tabular-nums"
          :class="netCashflow >= 0 ? 'text-stone-900' : 'text-rose-800'"
        >
          {{ netCashflow >= 0 ? '+' : '' }}{{ formatIdr(netCashflow) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">
          Rasio keluar {{ outRatioPercent }}% dari uang masuk
        </p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs flex flex-col justify-between">
        <div>
          <p class="text-xs font-medium text-stone-500">Backend &amp; Rekonsiliasi</p>
          <p class="mt-2 text-lg font-semibold text-stone-900">
            {{ isApiHealthy ? 'Terhubung' : 'Mode Fallback' }}
          </p>
        </div>
        <div class="mt-3 flex flex-wrap items-center gap-4 text-xs font-semibold">
          <button
            type="button"
            class="border-b border-stone-900 pb-0.5 text-stone-900 transition hover:border-stone-500 hover:text-stone-600"
            @click="emit('navigate', 'owner-ledger')"
          >
            Pembukuan →
          </button>
          <button
            type="button"
            class="border-b border-stone-400 pb-0.5 text-stone-600 transition hover:border-stone-900 hover:text-stone-900"
            @click="emit('navigate', 'owner-refund-audit')"
          >
            Audit Refund →
          </button>
        </div>
      </div>
    </div>

    <!-- Bar Rasio Kas Masuk vs Keluar -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
      <div class="flex flex-wrap items-center justify-between gap-2 text-xs">
        <span class="font-semibold text-stone-800">Proporsi Beban Kas Terhadap Pemasukan</span>
        <span class="tabular-nums text-stone-500">
          Keluar {{ formatIdr(cashOutAmount) }} / Masuk {{ formatIdr(cashInAmount) }} ({{ outRatioPercent }}%)
        </span>
      </div>
      <div class="mt-3 h-2 w-full overflow-hidden rounded-full bg-stone-100">
        <div
          class="h-full rounded-full bg-stone-800 transition-all duration-300"
          :style="{ width: `${outRatioPercent}%` }"
        />
      </div>
    </div>

    <!-- Rangkuman Arus Kas Terbaru -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
      <div class="flex flex-wrap items-center justify-between gap-3 border-b border-stone-100 pb-3.5">
        <div>
          <h3 class="text-sm font-semibold text-stone-900">Rangkuman Arus Kas Terbaru</h3>
          <p class="text-xs text-stone-500">Mutasi ringkas uang masuk, belanja operasional, dan refund.</p>
        </div>

        <div class="inline-flex items-center gap-1 rounded-lg border border-stone-200 bg-stone-50 p-0.5 text-xs">
          <button
            type="button"
            class="rounded-md px-2.5 py-1 font-medium transition"
            :class="flowFilter === 'ALL' ? 'bg-white text-stone-900 shadow-2xs' : 'text-stone-500 hover:text-stone-800'"
            @click="flowFilter = 'ALL'"
          >
            Semua
          </button>
          <button
            type="button"
            class="rounded-md px-2.5 py-1 font-medium transition"
            :class="flowFilter === 'IN' ? 'bg-white text-emerald-800 shadow-2xs' : 'text-stone-500 hover:text-stone-800'"
            @click="flowFilter = 'IN'"
          >
            Masuk
          </button>
          <button
            type="button"
            class="rounded-md px-2.5 py-1 font-medium transition"
            :class="flowFilter === 'OUT' ? 'bg-white text-rose-800 shadow-2xs' : 'text-stone-500 hover:text-stone-800'"
            @click="flowFilter = 'OUT'"
          >
            Keluar
          </button>
        </div>
      </div>

      <div class="mt-3 overflow-x-auto">
        <table class="w-full text-left text-xs">
          <thead>
            <tr class="border-b border-stone-100 text-[11px] uppercase tracking-wider text-stone-400">
              <th class="py-2 pr-3 font-semibold">Jam</th>
              <th class="py-2 pr-3 font-semibold">Kategori</th>
              <th class="py-2 pr-3 font-semibold">Keterangan</th>
              <th class="py-2 pr-3 font-semibold">Kanal</th>
              <th class="py-2 text-right font-semibold">Nominal</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr v-for="item in filteredCashflows" :key="item.id" class="text-stone-700">
              <td class="py-2.5 pr-3 font-mono tabular-nums text-stone-500">{{ item.time }}</td>
              <td class="py-2.5 pr-3 font-medium text-stone-900">{{ item.category }}</td>
              <td class="py-2.5 pr-3">{{ item.description }}</td>
              <td class="py-2.5 pr-3 text-stone-500">{{ item.channel }}</td>
              <td
                class="py-2.5 text-right font-semibold tabular-nums"
                :class="item.type === 'IN' ? 'text-emerald-700' : 'text-rose-700'"
              >
                {{ item.type === 'IN' ? '+' : '-' }}{{ formatIdr(item.amount) }}
              </td>
            </tr>
            <tr v-if="filteredCashflows.length === 0">
              <td colspan="5" class="py-6 text-center text-stone-400">
                Belum ada mutasi kas untuk filter ini.
              </td>
            </tr>
          </tbody>
        </table>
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