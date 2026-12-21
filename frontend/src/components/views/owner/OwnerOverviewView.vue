<!-- [Oultra29] {{ t('overview.title') }} - Editorial Cashflow & Operations -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import { formatDomainCategory, formatDomainChannel, formatSeedDescription } from '../../../i18n/domainFormatters'
const { t, locale } = useI18n()
import { computed, ref } from 'vue'
import type { AppViewId } from '../../../config/roleNav'
import {
  posNotifications,
  dispatchPosNotification,
  acknowledgePosNotification,
  clearAcknowledgedNotifications,
  type PosStation,
} from '../../../services/posDispatchStore'

type OrderCondition = 'SLOW_PREP' | 'UNACCEPTED' | 'NO_WAITER_ORDER'

interface OwnerOrderControlRow {
  id: string
  code: string
  tableLabel: string
  summary: string
  station: PosStation
  elapsedMinutes: number
  slaMinutes: number
  condition: OrderCondition
}

const queueFilter = ref<'ALL' | OrderCondition>('ALL')
const stationFilter = ref<'ALL' | PosStation>('ALL')
const customAlertNote = ref('')
const dispatchFeedback = ref('')

const ownerOrderControls = ref<OwnerOrderControlRow[]>([
  {
    id: 'CTL-01',
    code: 'ORD-204',
    tableLabel: 'Meja T-04',
    summary: 'Nasi Goreng Kecombrang x2, Pasta Aglio x1',
    station: 'KITCHEN',
    elapsedMinutes: 22,
    slaMinutes: 15,
    condition: 'SLOW_PREP',
  },
  {
    id: 'CTL-02',
    code: 'ORD-207',
    tableLabel: 'Meja T-11',
    summary: 'Kopi Susu Gula Aren x3, Matcha Latte x1',
    station: 'BAR',
    elapsedMinutes: 8,
    slaMinutes: 5,
    condition: 'UNACCEPTED',
  },
  {
    id: 'CTL-03',
    code: 'GUEST-T19',
    tableLabel: 'Meja T-19',
    summary: 'Tamu duduk 14 menit · belum ada draft waiter',
    station: 'WAITER',
    elapsedMinutes: 14,
    slaMinutes: 5,
    condition: 'NO_WAITER_ORDER',
  },
  {
    id: 'CTL-04',
    code: 'ORD-209',
    tableLabel: 'Meja T-02',
    summary: 'Verifikasi split bill & QRIS tertunda',
    station: 'CASHIER',
    elapsedMinutes: 11,
    slaMinutes: 5,
    condition: 'UNACCEPTED',
  },
])

const orderQueueStats = computed(() => ({
  all: ownerOrderControls.value.length,
  slow: ownerOrderControls.value.filter((r) => r.condition === 'SLOW_PREP').length,
  unaccepted: ownerOrderControls.value.filter((r) => r.condition === 'UNACCEPTED').length,
  noWaiterOrder: ownerOrderControls.value.filter((r) => r.condition === 'NO_WAITER_ORDER').length,
}))

const filteredOrderControls = computed(() =>
  ownerOrderControls.value.filter((row) => {
    const matchCond = queueFilter.value === 'ALL' || row.condition === queueFilter.value
    const matchStation = stationFilter.value === 'ALL' || row.station === stationFilter.value
    return matchCond && matchStation
  })
)

const queueTabLabel = (tab: 'ALL' | OrderCondition) => {
  if (tab === 'ALL') return locale.value === 'en' ? 'All Orders' : 'Semua Pesanan'
  if (tab === 'SLOW_PREP') return locale.value === 'en' ? 'Slow Prep' : 'Lambat Dibuat'
  if (tab === 'UNACCEPTED') return locale.value === 'en' ? 'Unaccepted' : 'Belum Diterima'
  return locale.value === 'en' ? 'No Waiter Order' : 'Belum Dibuat Waiter'
}

const conditionLabel = (cond: OrderCondition) => {
  if (cond === 'SLOW_PREP') return locale.value === 'en' ? 'Slow Prep' : 'Lambat Dibuat'
  if (cond === 'UNACCEPTED') return locale.value === 'en' ? 'Unaccepted' : 'Belum Diterima'
  return locale.value === 'en' ? 'Awaiting Waiter' : 'Belum Diinput Waiter'
}

const notifyStation = (row: OwnerOrderControlRow) => {
  const defaultMsg =
    row.condition === 'NO_WAITER_ORDER'
      ? 'Segera input pesanan tamu yang sudah duduk.'
      : row.condition === 'UNACCEPTED'
        ? 'Segera terima tiket pesanan agar antrean jalan.'
        : 'Segerakan pembuatan pesanan yang melewati SLA.'
  const note = customAlertNote.value.trim() || defaultMsg
  dispatchPosNotification({
    orderCode: row.code,
    tableLabel: row.tableLabel,
    station: row.station,
    reason: row.condition,
    message: note,
  })
  dispatchFeedback.value =
    locale.value === 'en'
      ? `Notification sent to ${row.station} for ${row.tableLabel} (${row.code}).`
      : `Notifikasi dikirim ke pos ${row.station} untuk ${row.tableLabel} (${row.code}).`
  customAlertNote.value = ''
}

const markAccepted = (id: string) => {
  ownerOrderControls.value = ownerOrderControls.value.map((row) =>
    row.id === id ? { ...row, condition: 'SLOW_PREP' } : row
  )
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

    <!-- [Oultra29] Kontrol Pesanan & Eskalasi Pos (Khusus OWNER) -->
    <div v-if="String(role).toUpperCase() === 'OWNER'" class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs space-y-4">
      <div class="flex flex-col gap-3 border-b border-stone-100 pb-4 lg:flex-row lg:items-center lg:justify-between">
        <div>
          <p class="text-[11px] font-semibold uppercase tracking-[0.18em] text-[#8C6239]">
            Live Order Control · Oultra29
          </p>
          <h3 class="text-lg font-semibold text-stone-900">
            {{ locale === 'en' ? 'Order Monitoring & Station Escalation' : 'Kontrol Pesanan & Notifikasi Pos' }}
          </h3>
          <p class="text-xs text-stone-500">
            {{
              locale === 'en'
                ? 'Track slow prep orders, unaccepted tickets, and seated guests awaiting waiter input.'
                : 'Pantau pesanan lambat dibuat, tiket belum diterima pos, dan tamu yang pesanannya belum dibuat waiter.'
            }}
          </p>
        </div>

        <div class="flex flex-wrap items-center gap-2 text-xs">
          <span class="rounded-full bg-stone-100 px-3 py-1 font-medium text-stone-700">
            {{ locale === 'en' ? 'All' : 'Semua' }}: {{ orderQueueStats.all }}
          </span>
          <span class="rounded-full bg-amber-50 px-3 py-1 font-semibold text-amber-800">
            {{ locale === 'en' ? 'Slow Prep' : 'Lambat' }}: {{ orderQueueStats.slow }}
          </span>
          <span class="rounded-full bg-rose-50 px-3 py-1 font-semibold text-rose-700">
            {{ locale === 'en' ? 'Unaccepted' : 'Belum Diterima' }}: {{ orderQueueStats.unaccepted }}
          </span>
          <span class="rounded-full bg-sky-50 px-3 py-1 font-semibold text-sky-800">
            {{ locale === 'en' ? 'No Waiter Order' : 'Belum Diinput' }}: {{ orderQueueStats.noWaiterOrder }}
          </span>
        </div>
      </div>

      <!-- Filter Status & Pos -->
      <div class="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div class="flex flex-wrap gap-1.5 text-xs">
          <button
            v-for="tab in (['ALL', 'SLOW_PREP', 'UNACCEPTED', 'NO_WAITER_ORDER'] as const)"
            :key="tab"
            type="button"
            class="rounded-lg border px-3 py-1.5 font-medium transition"
            :class="queueFilter === tab ? 'border-[#1E1713] bg-[#1E1713] text-white' : 'border-stone-200 bg-stone-50 text-stone-600 hover:bg-stone-100'"
            @click="queueFilter = tab"
          >
            {{ queueTabLabel(tab) }}
          </button>
        </div>

        <div class="flex flex-wrap items-center gap-2">
          <select
            v-model="stationFilter"
            class="rounded-xl border border-stone-300 bg-white px-3 py-1.5 text-xs font-medium text-stone-800"
          >
            <option value="ALL">{{ locale === 'en' ? 'All Stations' : 'Semua Pos' }}</option>
            <option value="WAITER">WAITER</option>
            <option value="KITCHEN">KITCHEN</option>
            <option value="BAR">BAR</option>
            <option value="CASHIER">CASHIER</option>
          </select>
          <input
            v-model="customAlertNote"
            type="text"
            :placeholder="locale === 'en' ? 'Optional urgent note...' : 'Catatan darurat (opsional)...'"
            class="w-48 rounded-xl border border-stone-300 px-3 py-1.5 text-xs text-stone-800 sm:w-56"
          />
        </div>
      </div>

      <p v-if="dispatchFeedback" class="rounded-xl border border-emerald-200 bg-emerald-50 px-3.5 py-2 text-xs font-medium text-emerald-800">
        {{ dispatchFeedback }}
      </p>

      <!-- Tabel Kontrol Pesanan -->
      <div class="overflow-x-auto">
        <table class="w-full text-left text-sm">
          <thead>
            <tr class="border-b border-stone-100 text-[11px] uppercase tracking-wider text-stone-400">
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Ticket / Table' : 'Kode / Meja' }}</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Items' : 'Ringkasan' }}</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Station' : 'Pos Tujuan' }}</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Elapsed' : 'Durasi' }}</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Condition' : 'Kondisi' }}</th>
              <th class="py-2 text-right font-semibold">{{ locale === 'en' ? 'Notify Pos' : 'Aksi Pos' }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr v-for="row in filteredOrderControls" :key="row.id">
              <td class="py-3 pr-3">
                <div class="font-mono text-xs font-semibold text-stone-900">{{ row.code }}</div>
                <div class="text-xs text-stone-500">{{ row.tableLabel }}</div>
              </td>
              <td class="py-3 pr-3 text-xs text-stone-700">{{ row.summary }}</td>
              <td class="py-3 pr-3">
                <span class="rounded-md border border-stone-200 bg-stone-50 px-2 py-0.5 font-mono text-[11px] font-semibold text-stone-800">
                  {{ row.station }}
                </span>
              </td>
              <td class="py-3 pr-3 font-mono text-xs tabular-nums" :class="row.elapsedMinutes >= 15 ? 'font-semibold text-rose-700' : 'text-stone-600'">
                {{ row.elapsedMinutes }}m (SLA {{ row.slaMinutes }}m)
              </td>
              <td class="py-3 pr-3 text-xs">
                <span
                  class="rounded-full px-2.5 py-0.5 font-semibold"
                  :class="
                    row.condition === 'SLOW_PREP'
                      ? 'bg-amber-50 text-amber-800'
                      : row.condition === 'UNACCEPTED'
                        ? 'bg-rose-50 text-rose-700'
                        : 'bg-sky-50 text-sky-800'
                  "
                >
                  {{ conditionLabel(row.condition) }}
                </span>
              </td>
              <td class="py-3 text-right">
                <div class="inline-flex flex-wrap justify-end gap-1.5">
                  <button
                    type="button"
                    class="rounded-lg bg-[#1E1713] px-3 py-1.5 text-xs font-semibold text-white transition hover:bg-[#332720]"
                    @click="notifyStation(row)"
                  >
                    {{ locale === 'en' ? 'Expedite Pos' : 'Segerakan Pos' }}
                  </button>
                  <button
                    v-if="row.condition === 'UNACCEPTED'"
                    type="button"
                    class="rounded-lg border border-emerald-300 bg-emerald-50 px-2.5 py-1.5 text-xs font-medium text-emerald-800 transition hover:bg-emerald-100"
                    @click="markAccepted(row.id)"
                  >
                    {{ locale === 'en' ? 'Accept' : 'Tandai Diterima' }}
                  </button>
                </div>
              </td>
            </tr>
            <tr v-if="filteredOrderControls.length === 0">
              <td colspan="6" class="py-6 text-center text-sm text-stone-400">
                {{ locale === 'en' ? 'No orders match the current filter.' : 'Tidak ada pesanan sesuai filter saat ini.' }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Log Notifikasi Aktif ke Pos -->
      <div class="rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] p-3.5 space-y-2.5">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <span class="font-mono text-xs font-bold text-[#6E492B]">
            {{ locale === 'en' ? 'SENT POS NOTIFICATIONS' : 'LOG NOTIFIKASI TERKIRIM KE POS' }} ({{ posNotifications.length }})
          </span>
          <button
            v-if="posNotifications.some((n) => n.acknowledged)"
            type="button"
            class="text-xs font-medium text-stone-600 underline hover:text-stone-900"
            @click="clearAcknowledgedNotifications"
          >
            {{ locale === 'en' ? 'Clear acknowledged' : 'Bersihkan yang dikonfirmasi' }}
          </button>
        </div>

        <div v-if="posNotifications.length === 0" class="text-xs text-stone-500">
          {{ locale === 'en' ? 'No escalations dispatched yet.' : 'Belum ada notifikasi eskalasi yang dikirim.' }}
        </div>
        <div v-else class="space-y-1.5">
          <div
            v-for="ntf in posNotifications.slice(0, 6)"
            :key="ntf.id"
            class="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-[#E6DDD2] bg-white px-3 py-2 text-xs"
          >
            <div class="space-y-0.5">
              <span class="font-mono font-semibold text-[#1E1713]">[{{ ntf.station }}]</span>
              <span class="ml-1.5 font-medium text-stone-900">{{ ntf.tableLabel }} · {{ ntf.orderCode }}</span>
              <span class="ml-1.5 text-stone-600">— {{ ntf.message }}</span>
              <span class="ml-1.5 font-mono text-[11px] text-stone-400">({{ ntf.createdAt }})</span>
            </div>
            <button
              type="button"
              class="rounded-md border px-2 py-1 text-[11px] font-medium"
              :class="ntf.acknowledged ? 'border-emerald-200 bg-emerald-50 text-emerald-700' : 'border-amber-300 bg-amber-50 text-amber-800'"
              @click="acknowledgePosNotification(ntf.id)"
            >
              {{ ntf.acknowledged ? (locale === 'en' ? 'Acknowledged' : 'Diterima Pos') : (locale === 'en' ? 'Mark Ack' : 'Konfirmasi') }}
            </button>
          </div>
        </div>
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