<!-- [Oultra29] {{ t('overview.title') }} - Editorial Cashflow & Operations -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import { formatDomainCategory, formatDomainChannel, formatSeedDescription } from '../../../i18n/domainFormatters'
const { t, locale } = useI18n()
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
    <!-- [Oultra29] Banner Editorial Atas (tanpa indikator API) -->
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-gradient-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-2">
        <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
          Nadira Cafe &amp; Resto · {{ role }}
        </p>
        <h2 class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]">
          {{ t('overview.businessSummary') }}
        </h2>
        <div class="mt-1 h-[2px] w-16 rounded-full bg-[#C99A6B]" />
      </div>
    </div>

    <!-- Rekap Uang Masuk, Keluar & Saldo Bersih -->
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">{{ t('overview.cashInToday') }}</p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-emerald-800">
          {{ formatIdr(cashInAmount) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">
          {{ formatNumber(orderCount) }} order aktif / terpantau
        </p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">{{ t('overview.cashOutToday') }}</p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-rose-800">
          {{ formatIdr(cashOutAmount) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">
          {{ t('overview.refundIncluded', { amount: formatIdr(refundAmount) }) }}
        </p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-xs font-medium text-stone-500">{{ t('overview.netCashBalance') }}</p>
        <p
          class="mt-2 text-2xl font-semibold tabular-nums"
          :class="netCashflow >= 0 ? 'text-stone-900' : 'text-rose-800'"
        >
          {{ netCashflow >= 0 ? '+' : '' }}{{ formatIdr(netCashflow) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">
          {{ t('overview.outRatio', { pct: outRatioPercent }) }}
        </p>
      </div>

      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs flex flex-col justify-between">
        <div>
          <p class="text-xs font-medium text-stone-500">{{ t('overview.backendReconciliation') }}</p>
          <p class="mt-2 text-lg font-semibold text-stone-900">
            {{ isApiHealthy ? t('overview.connected') : t('overview.fallbackMode') }}
          </p>
        </div>
        <div class="mt-3 flex flex-wrap items-center gap-4 text-xs font-semibold">
          <button
            type="button"
            class="border-b border-stone-900 pb-0.5 text-stone-900 transition hover:border-stone-500 hover:text-stone-600"
            @click="emit('navigate', 'owner-ledger')"
          >
            {{ t('overview.bookkeeping') }} →
          </button>
          <button
            type="button"
            class="border-b border-stone-400 pb-0.5 text-stone-600 transition hover:border-stone-900 hover:text-stone-900"
            @click="emit('navigate', 'owner-refund-audit')"
          >
            {{ t('overview.refundAudit') }} →
          </button>
        </div>
      </div>
    </div>

    <!-- Bar Rasio Kas Masuk vs Keluar -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
      <div class="flex flex-wrap items-center justify-between gap-2 text-xs">
        <span class="font-semibold text-stone-800">{{ t('overview.cashRatioTitle') }}</span>
        <span class="tabular-nums text-stone-500">
          {{ t('overview.outOfInRatio', { out: formatIdr(cashOutAmount), in: formatIdr(cashInAmount), pct: outRatioPercent }) }}
        </span>
      </div>
      <div class="mt-3 h-2 w-full overflow-hidden rounded-full bg-stone-100">
        <div
          class="h-full rounded-full bg-stone-800 transition-all duration-300"
          :style="{ width: `${outRatioPercent}%` }"
        />
      </div>
    </div>

    <!-- {{ t('overview.recentCashflow') }} -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
      <div class="flex flex-wrap items-center justify-between gap-3 border-b border-stone-100 pb-3.5">
        <div>
          <h3 class="text-sm font-semibold text-stone-900">{{ t('overview.recentCashflow') }}</h3>
          <p class="text-xs text-stone-500">{{ t('overview.mutationHint') }}</p>
        </div>

        <div class="inline-flex items-center gap-1 rounded-lg border border-stone-200 bg-stone-50 p-0.5 text-xs">
          <button
            type="button"
            class="rounded-md px-2.5 py-1 font-medium transition"
            :class="flowFilter === 'ALL' ? 'bg-white text-stone-900 shadow-2xs' : 'text-stone-500 hover:text-stone-800'"
            @click="flowFilter = 'ALL'"
          >
            {{ t('overview.filterAll') }}
          </button>
          <button
            type="button"
            class="rounded-md px-2.5 py-1 font-medium transition"
            :class="flowFilter === 'IN' ? 'bg-white text-emerald-800 shadow-2xs' : 'text-stone-500 hover:text-stone-800'"
            @click="flowFilter = 'IN'"
          >
            {{ t('overview.filterIn') }}
          </button>
          <button
            type="button"
            class="rounded-md px-2.5 py-1 font-medium transition"
            :class="flowFilter === 'OUT' ? 'bg-white text-rose-800 shadow-2xs' : 'text-stone-500 hover:text-stone-800'"
            @click="flowFilter = 'OUT'"
          >
            {{ t('overview.filterOut') }}
          </button>
        </div>
      </div>

      <div class="mt-3 overflow-x-auto">
        <table class="w-full text-left text-xs">
          <thead>
            <tr class="border-b border-stone-100 text-[11px] uppercase tracking-wider text-stone-400">
              <th class="py-2 pr-3 font-semibold">{{ t('overview.colTime') }}</th>
              <th class="py-2 pr-3 font-semibold">{{ t('overview.colCategory') }}</th>
              <th class="py-2 pr-3 font-semibold">{{ t('overview.colDescription') }}</th>
              <th class="py-2 pr-3 font-semibold">{{ t('overview.colChannel') }}</th>
              <th class="py-2 text-right font-semibold">{{ t('overview.colAmount') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr v-for="item in filteredCashflows" :key="item.id" class="text-stone-700">
              <td class="py-2.5 pr-3 font-mono tabular-nums text-stone-500">{{ item.time }}</td>
              <td class="py-2.5 pr-3 font-medium text-stone-900">{{ formatDomainCategory(item.category, locale) }}</td>
              <td class="py-2.5 pr-3">{{ formatSeedDescription(item.description, locale) }}</td>
              <td class="py-2.5 pr-3 text-stone-500">{{ formatDomainChannel(item.channel, locale) }}</td>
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
          <span class="text-sm font-semibold text-stone-900">{{ t('overview.menuCatalog') }}</span>
          <span class="text-xs text-stone-400 transition group-hover:translate-x-0.5 group-hover:text-stone-700">→</span>
        </div>
        <p class="mt-1.5 text-xs text-stone-500">
          {{ t('overview.menuCardDesc') }}
        </p>
      </button>

      <button
        type="button"
        class="group rounded-2xl border border-stone-200 bg-white p-5 text-left transition hover:border-stone-400"
        @click="emit('navigate', 'owner-staff')"
      >
        <div class="flex items-center justify-between">
          <span class="text-sm font-semibold text-stone-900">{{ t('overview.staffCardTitle') }}</span>
          <span class="text-xs text-stone-400 transition group-hover:translate-x-0.5 group-hover:text-stone-700">→</span>
        </div>
        <p class="mt-1.5 text-xs text-stone-500">
          {{ t('overview.staffCardDesc') }}
        </p>
      </button>
    </div>
  </section>
</template>