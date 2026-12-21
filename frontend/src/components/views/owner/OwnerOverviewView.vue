<!-- [Oultra29] {{ t('overview.title') }} - Editorial Cashflow & Operations -->
<script setup lang="ts">
// [Oultra29] Restored required Vue, navigation, and POS dispatch imports
import { computed, onMounted, onUnmounted, ref } from 'vue'
import type { AppViewId } from '../../../config/roleNav'
import {
  posNotifications,
  dispatchPosNotification,
  acknowledgePosNotification,
  clearAcknowledgedNotifications,
  type PosStation,
} from '../../../services/posDispatchStore'

import { useI18n } from 'vue-i18n'
import { formatDomainCategory, formatDomainChannel, formatSeedDescription } from '../../../i18n/domainFormatters'
const { t, locale } = useI18n()
// [Oultra29] Restored OrderCondition & OwnerOrderControlRow types for SLA monitoring
type OrderCondition = 'NOT_STARTED' | 'LATE_DELIVERY' | 'WRONG_TABLE' | 'NO_WAITER_ORDER'
type OrderItemKind = 'FOOD' | 'DRINK' | 'GUEST'

interface OwnerOrderControlRow {
  id: string
  code: string
  tableLabel: string
  summary: string
  kind: OrderItemKind
  station: PosStation
  elapsedMinutes: number
  slaMinutes: number
  condition: OrderCondition
  slaEscalated: boolean
}
const queueFilter = ref<'ALL' | OrderCondition>('ALL')
const stationFilter = ref<'ALL' | PosStation>('ALL')
const customAlertNote = ref('')
const dispatchFeedback = ref('')
const slaTickTimer = ref<number | null>(null)

const ownerOrderControls = ref<OwnerOrderControlRow[]>([
  {
    id: 'CTL-01',
    code: 'ORD-204',
    tableLabel: 'Meja T-04',
    summary: 'Nasi Goreng Kecombrang x2, Pasta Aglio x1',
    kind: 'FOOD',
    station: 'CHEF',
    elapsedMinutes: 20,
    slaMinutes: 20,
    condition: 'NOT_STARTED',
    slaEscalated: false,
  },
  {
    id: 'CTL-02',
    code: 'ORD-207',
    tableLabel: 'Meja T-11',
    summary: 'Kopi Susu Gula Aren x3, Matcha Latte x1',
    kind: 'DRINK',
    station: 'BAR',
    elapsedMinutes: 15,
    slaMinutes: 15,
    condition: 'NOT_STARTED',
    slaEscalated: false,
  },
  {
    id: 'CTL-03',
    code: 'GUEST-T19',
    tableLabel: 'Meja T-19',
    summary: 'Tamu duduk 14 menit · pesanan belum diambil waiter',
    kind: 'GUEST',
    station: 'WAITER',
    elapsedMinutes: 14,
    slaMinutes: 5,
    condition: 'NO_WAITER_ORDER',
    slaEscalated: false,
  },
  {
    id: 'CTL-04',
    code: 'ORD-209',
    tableLabel: 'Meja T-02 -> T-08',
    summary: 'Butter Croissant x2, V60 House Blend x1 tertukar meja',
    kind: 'FOOD',
    station: 'WAITER',
    elapsedMinutes: 9,
    slaMinutes: 20,
    condition: 'WRONG_TABLE',
    slaEscalated: false,
  },
  {
    id: 'CTL-05',
    code: 'ORD-212',
    tableLabel: 'Meja T-06',
    summary: 'Es Kopi Susu Nadira x2 (siap saji, belum diantar)',
    kind: 'DRINK',
    station: 'WAITER',
    elapsedMinutes: 16,
    slaMinutes: 15,
    condition: 'LATE_DELIVERY',
    slaEscalated: false,
  },
])

const evaluateSlaEscalations = () => {
  let triggeredCount = 0
  ownerOrderControls.value = ownerOrderControls.value.map((row) => {
    if (row.slaEscalated || row.condition === 'NO_WAITER_ORDER') return row

    if (row.kind === 'DRINK' && row.elapsedMinutes >= 15) {
      triggeredCount += 1
      dispatchPosNotification({
        orderCode: row.code,
        tableLabel: row.tableLabel,
        station: 'BAR',
        recipients: ['WAITER', 'BAR', 'OWNER'],
        reason: 'DRINK_SLA_15M',
        message: `Minuman ${row.elapsedMinutes} menit belum siap (${row.summary}) — eskalasi ke Waiter, Barista & Owner.`,
      })
      return { ...row, slaEscalated: true }
    }

    if (row.kind === 'FOOD' && row.elapsedMinutes >= 20) {
      triggeredCount += 1
      dispatchPosNotification({
        orderCode: row.code,
        tableLabel: row.tableLabel,
        station: 'CHEF',
        recipients: ['CHEF', 'WAITER', 'OWNER'],
        reason: 'FOOD_SLA_20M',
        message: `Makanan ${row.elapsedMinutes} menit belum siap (${row.summary}) — eskalasi ke Chef, Waiter & Owner.`,
      })
      return { ...row, slaEscalated: true }
    }

    return row
  })

  if (triggeredCount > 0) {
    dispatchFeedback.value =
      locale.value === 'en'
        ? `${triggeredCount} SLA escalation(s) auto-dispatched (Drink >=15m, Food >=20m).`
        : `${triggeredCount} notifikasi SLA otomatis terkirim (Minuman >=15m, Makanan >=20m).`
  }
}

onMounted(() => {
  evaluateSlaEscalations()
  slaTickTimer.value = window.setInterval(() => {
    ownerOrderControls.value = ownerOrderControls.value.map((row) => ({
      ...row,
      elapsedMinutes: row.elapsedMinutes + 1,
    }))
    evaluateSlaEscalations()
  }, 60000)
})

onUnmounted(() => {
  if (slaTickTimer.value !== null) {
    window.clearInterval(slaTickTimer.value)
    slaTickTimer.value = null
  }
})

const orderQueueStats = computed(() => ({
  all: ownerOrderControls.value.length,
  notStarted: ownerOrderControls.value.filter((r) => r.condition === 'NOT_STARTED').length,
  lateDelivery: ownerOrderControls.value.filter((r) => r.condition === 'LATE_DELIVERY').length,
  wrongTable: ownerOrderControls.value.filter((r) => r.condition === 'WRONG_TABLE').length,
  noWaiterOrder: ownerOrderControls.value.filter((r) => r.condition === 'NO_WAITER_ORDER').length,
}))

const filteredOrderControls = computed(() =>
  ownerOrderControls.value.filter((row) => {
    const matchCond = queueFilter.value === 'ALL' || row.condition === queueFilter.value
    const matchStation =
      stationFilter.value === 'ALL' ||
      row.station === stationFilter.value ||
      (stationFilter.value === 'KITCHEN' && row.station === 'CHEF')
    return matchCond && matchStation
  })
)

const queueTabLabel = (tab: 'ALL' | OrderCondition) => {
  if (tab === 'ALL') return locale.value === 'en' ? 'All Orders' : 'Semua'
  if (tab === 'NOT_STARTED') return locale.value === 'en' ? 'Not Started' : 'Belum Dibuat'
  if (tab === 'LATE_DELIVERY') return locale.value === 'en' ? 'Late Delivery' : 'Lambat Diantar'
  if (tab === 'WRONG_TABLE') return locale.value === 'en' ? 'Wrong Table' : 'Salah Meja'
  return locale.value === 'en' ? 'No Waiter Order' : 'Belum Diambil Waiter'
}

const conditionLabel = (cond: OrderCondition) => {
  if (cond === 'NOT_STARTED') return locale.value === 'en' ? 'Not Started' : 'Belum Dibuat'
  if (cond === 'LATE_DELIVERY') return locale.value === 'en' ? 'Late Delivery' : 'Lambat Diantar'
  if (cond === 'WRONG_TABLE') return locale.value === 'en' ? 'Wrong Table' : 'Salah Meja'
  return locale.value === 'en' ? 'Awaiting Waiter' : 'Belum Diambil Waiter'
}

const notifyStation = (row: OwnerOrderControlRow) => {
  const recipients: PosStation[] =
    row.kind === 'DRINK'
      ? ['WAITER', 'BAR', 'OWNER']
      : row.kind === 'FOOD'
        ? ['CHEF', 'WAITER', 'OWNER']
        : ['WAITER', 'OWNER']

  const defaultMsg =
    row.condition === 'NO_WAITER_ORDER'
      ? 'Segera ambil dan input pesanan makanan/minuman tamu yang sudah duduk.'
      : row.condition === 'LATE_DELIVERY'
        ? 'Pesanan sudah jadi, segera antar ke meja tamu.'
        : row.condition === 'WRONG_TABLE'
          ? 'Cek ulang nomor meja dan perbaiki pengantaran pesanan.'
          : row.kind === 'DRINK'
            ? 'Segerakan pembuatan minuman (SLA 15m).'
            : 'Segerakan pembuatan makanan (SLA 20m).'

  const note = customAlertNote.value.trim() || defaultMsg
  dispatchPosNotification({
    orderCode: row.code,
    tableLabel: row.tableLabel,
    station: row.station,
    recipients,
    reason:
      row.kind === 'DRINK' && row.elapsedMinutes >= 15
        ? 'DRINK_SLA_15M'
        : row.kind === 'FOOD' && row.elapsedMinutes >= 20
          ? 'FOOD_SLA_20M'
          : row.condition,
    message: note,
  })
  dispatchFeedback.value =
    locale.value === 'en'
      ? `Notified ${recipients.join(', ')} for ${row.tableLabel} (${row.code}).`
      : `Notifikasi terkirim ke ${recipients.join(', ')} untuk ${row.tableLabel} (${row.code}).`
  customAlertNote.value = ''
}

const markAccepted = (id: string) => {
  ownerOrderControls.value = ownerOrderControls.value.filter((row) => row.id !== id)
  dispatchFeedback.value =
    locale.value === 'en' ? 'Order issue resolved and removed from queue.' : 'Kendala pesanan ditandai selesai dan dihapus dari antrean.'
}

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
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-linear-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-2">
        <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
          Nadira Cafe &amp; Resto · {{ role }}
        </p>
        <h2 class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]">
          {{ t('overview.businessSummary') }}
        </h2>
        <div class="mt-1 h-0.5 w-16 rounded-full bg-[#C99A6B]" />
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
  

    <!-- [Oultra29] Kontrol Pesanan & Eskalasi Pos (Ringkas, di bawah Rangkuman Arus Kas) -->
    <div v-if="String(role).toUpperCase() === 'OWNER'" class="rounded-2xl border border-stone-200/90 bg-white p-4 shadow-xs space-y-3">
      <div class="flex flex-col gap-2 border-b border-stone-100 pb-2.5 lg:flex-row lg:items-center lg:justify-between">
        <div class="flex flex-wrap items-center gap-2">
          <h3 class="text-sm font-semibold text-stone-900">
            {{ locale === 'en' ? 'Order Control & Pos Escalation' : 'Kontrol Pesanan & Notifikasi Pos' }}
          </h3>
          <span class="rounded-full bg-stone-100 px-2 py-0.5 text-[11px] font-medium text-stone-700">
            {{ orderQueueStats.all }}
          </span>
          <span class="rounded-full bg-amber-50 px-2 py-0.5 text-[11px] font-semibold text-amber-800">
            {{ locale === 'en' ? 'Slow' : 'Lambat' }} {{ orderQueueStats.notStarted }}
          </span>
          <span class="rounded-full bg-rose-50 px-2 py-0.5 text-[11px] font-semibold text-rose-700">
            {{ locale === 'en' ? 'Unaccepted' : 'Pending' }} {{ orderQueueStats.lateDelivery }}
          </span>
          <span class="rounded-full bg-sky-50 px-2 py-0.5 text-[11px] font-semibold text-sky-800">
            {{ locale === 'en' ? 'No Order' : 'Belum Input' }} {{ orderQueueStats.noWaiterOrder }}
          </span>
          <span class="rounded-full bg-rose-50 px-2 py-0.5 text-[11px] font-semibold text-rose-700">{{ locale === 'en' ? 'Wrong Table' : 'Salah Meja' }} {{ orderQueueStats.wrongTable }}</span>
        </div>

        <div class="flex flex-wrap items-center gap-1.5 text-xs">
          <button
            v-for="tab in (['ALL', 'NOT_STARTED', 'LATE_DELIVERY', 'WRONG_TABLE', 'NO_WAITER_ORDER'] as const)"
            :key="tab"
            type="button"
            class="rounded-lg border px-2.5 py-1 text-[11px] font-medium transition"
            :class="queueFilter === tab ? 'border-[#1E1713] bg-[#1E1713] text-white' : 'border-stone-200 bg-stone-50 text-stone-600 hover:bg-stone-100'"
            @click="queueFilter = tab"
          >
            {{ queueTabLabel(tab) }}
          </button>
          <select
            v-model="stationFilter"
            class="rounded-lg border border-stone-300 bg-white px-2 py-1 text-[11px] font-medium text-stone-800"
          >
            <option value="ALL">{{ locale === 'en' ? 'All Pos' : 'Semua Pos' }}</option>
            <option value="WAITER">WAITER</option>
            <option value="KITCHEN">KITCHEN</option>
            <option value="BAR">BAR</option>
            <option value="CHEF">CHEF</option>
            <option value="OWNER">OWNER</option>
            <option value="CASHIER">CASHIER</option>
          </select>
          <input
            v-model="customAlertNote"
            type="text"
            :placeholder="locale === 'en' ? 'Note...' : 'Catatan...'"
            class="w-32 rounded-lg border border-stone-300 px-2 py-1 text-[11px] text-stone-800 sm:w-40"
          />
        </div>
      </div>

      <p v-if="dispatchFeedback" class="rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-1.5 text-[11px] font-medium text-emerald-800">
        {{ dispatchFeedback }}
      </p>

      <div class="max-h-60 overflow-y-auto overflow-x-auto">
        <table class="w-full text-left text-xs">
          <thead class="sticky top-0 bg-white">
            <tr class="border-b border-stone-100 text-[10px] uppercase tracking-wider text-stone-400">
              <th class="py-1.5 pr-2 font-semibold">{{ locale === 'en' ? 'Order / Table' : 'Kode / Meja' }}</th>
              <th class="py-1.5 pr-2 font-semibold">{{ locale === 'en' ? 'Summary' : 'Ringkasan' }}</th>
              <th class="py-1.5 pr-2 font-semibold">{{ locale === 'en' ? 'Pos' : 'Pos' }}</th>
              <th class="py-1.5 pr-2 font-semibold">{{ locale === 'en' ? 'Time' : 'Durasi' }}</th>
              <th class="py-1.5 pr-2 font-semibold">{{ locale === 'en' ? 'Status' : 'Kondisi' }}</th>
              <th class="py-1.5 text-right font-semibold">{{ locale === 'en' ? 'Action' : 'Aksi' }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr v-for="row in filteredOrderControls" :key="row.id">
              <td class="py-2 pr-2 whitespace-nowrap">
                <span class="font-mono font-semibold text-stone-900">{{ row.code }}</span>
                <span class="ml-1 text-stone-500">{{ row.tableLabel }}</span>
              </td>
              <td class="py-2 pr-2 text-stone-700">{{ row.summary }}</td>
              <td class="py-2 pr-2 whitespace-nowrap">
                <span class="rounded border border-stone-200 bg-stone-50 px-1.5 py-0.5 font-mono text-[10px] font-semibold text-stone-800">
                  {{ row.station }}
                </span>
              </td>
              <td class="py-2 pr-2 whitespace-nowrap font-mono tabular-nums" :class="row.elapsedMinutes >= 15 ? 'font-semibold text-rose-700' : 'text-stone-600'">
                {{ row.elapsedMinutes }}m/{{ row.slaMinutes }}m
              </td>
              <td class="py-2 pr-2 whitespace-nowrap">
                <span
                  class="rounded-full px-2 py-0.5 text-[10px] font-semibold"
                  :class="
                    row.condition === 'NOT_STARTED' ? 'bg-amber-50 text-amber-800' : row.condition === 'LATE_DELIVERY' ? 'bg-orange-50 text-orange-800' : row.condition === 'WRONG_TABLE' ? 'bg-rose-50 text-rose-700' : 'bg-sky-50 text-sky-800'
                  "
                >
                  {{ conditionLabel(row.condition) }}
                </span>
              </td>
              <td class="py-2 text-right whitespace-nowrap">
                <div class="inline-flex items-center gap-1">
                  <button
                    type="button"
                    class="rounded-md bg-[#1E1713] px-2.5 py-1 text-[11px] font-semibold text-white transition hover:bg-[#332720]"
                    @click="notifyStation(row)"
                  >
                    {{ locale === 'en' ? 'Expedite' : 'Segerakan' }}
                  </button>
                  <button
                    v-if="row.condition === 'WRONG_TABLE' || row.condition === 'LATE_DELIVERY'"
                    type="button"
                    class="rounded-md border border-emerald-300 bg-emerald-50 px-2 py-1 text-[11px] font-medium text-emerald-800 transition hover:bg-emerald-100"
                    @click="markAccepted(row.id)"
                  >
                    {{ locale === 'en' ? 'Accept' : 'Terima' }}
                  </button>
                </div>
              </td>
            </tr>
            <tr v-if="filteredOrderControls.length === 0">
              <td colspan="6" class="py-4 text-center text-stone-400">
                {{ locale === 'en' ? 'No orders match.' : 'Tidak ada pesanan sesuai filter.' }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <div v-if="posNotifications.length > 0" class="rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] px-3 py-2 space-y-1">
        <div class="flex items-center justify-between text-[11px]">
          <span class="font-mono font-bold text-[#6E492B]">
            {{ locale === 'en' ? 'SENT NOTIFICATIONS' : 'NOTIFIKASI TERKIRIM' }} ({{ posNotifications.length }})
          </span>
          <button
            v-if="posNotifications.some((n) => n.acknowledged)"
            type="button"
            class="text-stone-600 underline hover:text-stone-900"
            @click="clearAcknowledgedNotifications"
          >
            {{ locale === 'en' ? 'Clear ack' : 'Bersihkan ack' }}
          </button>
        </div>
        <div
          v-for="ntf in posNotifications.slice(0, 3)"
          :key="ntf.id"
          class="flex items-center justify-between gap-2 rounded-lg border border-[#E6DDD2] bg-white px-2.5 py-1.5 text-[11px]"
        >
          <div class="truncate">
            <span class="font-mono font-semibold text-[#1E1713]">[{{ (ntf.recipients && ntf.recipients.length ? ntf.recipients.join(", ") : ntf.station) }}]</span>
            <span class="ml-1 font-medium text-stone-900">{{ ntf.tableLabel }} · {{ ntf.orderCode }}</span>
            <span class="ml-1 text-stone-600">— {{ ntf.message }}</span>
          </div>
          <button
            type="button"
            class="shrink-0 rounded border px-2 py-0.5 text-[10px] font-medium"
            :class="ntf.acknowledged ? 'border-emerald-200 bg-emerald-50 text-emerald-700' : 'border-amber-300 bg-amber-50 text-amber-800'"
            @click="acknowledgePosNotification(ntf.id)"
          >
            {{ ntf.acknowledged ? 'Ack' : 'Konfirmasi' }}
          </button>
        </div>
      </div>
    </div>
</section>
</template>