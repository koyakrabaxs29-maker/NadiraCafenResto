<!-- [Oultra29] Menu {{ t('reservations.tableLabel') }} - Terintegrasi Akun Waitress -->
<script setup lang="ts">
import { translateDomainLabel } from '../../../i18n/domainLabels'
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'

export interface ReservationMenuOption {
  id: string
  name: string
  price: number
  category: 'Coffee' | 'Resto' | 'Pastry'
}

export interface ReservationOrderItem {
  menuId: string
  name: string
  qty: number
  price: number
}

export interface ReservationRecord {
  id: string
  tableCode: string
  customerName: string
  guestCount: number
  arrivalTime: string
  status: 'Menunggu' | 'Dikonfirmasi' | 'Check-In' | 'Batal'
  preOrderItems: ReservationOrderItem[]
  assignedWaiter: string
  notes?: string
}

const props = withDefaults(
  defineProps<{
    role?: string
  }>(),
  {
    role: 'WAITER',
  }
)
import { formatReservationStatus, formatSeedDescription } from '../../../i18n/domainFormatters'
const { t, locale } = useI18n()

const menuCatalog: ReservationMenuOption[] = [
  { id: 'M-01', name: 'Kopi Susu Gula Aren', price: 28000, category: 'Coffee' },
  { id: 'M-02', name: 'V60 House Blend', price: 32000, category: 'Coffee' },
  { id: 'M-03', name: 'Nasi Goreng Kecombrang', price: 48000, category: 'Resto' },
  { id: 'M-04', name: 'Pasta Aglio e Olio', price: 52000, category: 'Resto' },
  { id: 'M-05', name: 'Butter Croissant', price: 26000, category: 'Pastry' },
  { id: 'M-06', name: 'Basque Burnt Cheesecake', price: 38000, category: 'Pastry' },
]

const tableOptions = Array.from({ length: 30 }, (_, idx) => {
  const num = String(idx + 1).padStart(2, '0')
  return `T-${num}`
})

const reservations = ref<ReservationRecord[]>([
  {
    id: 'RSV-201',
    tableCode: 'T-05',
    customerName: 'Bu Ratna',
    guestCount: 4,
    arrivalTime: '18:30',
    status: 'Dikonfirmasi',
    assignedWaiter: 'Raka (T-01..T-15)',
    preOrderItems: [
      { menuId: 'M-03', name: 'Nasi Goreng Kecombrang', qty: 2, price: 48000 },
      { menuId: 'M-01', name: 'Kopi Susu Gula Aren', qty: 2, price: 28000 },
    ],
    notes: 'Minta area dekat jendela',
  },
  {
    id: 'RSV-202',
    tableCode: 'T-18',
    customerName: 'Dimas Pratama',
    guestCount: 2,
    arrivalTime: '19:15',
    status: 'Menunggu',
    assignedWaiter: 'Nadia (T-16..T-30)',
    preOrderItems: [],
  },
])

const selectedTable = ref<string>('T-08')
const customerName = ref<string>('')
const guestCount = ref<number>(2)
const arrivalTime = ref<string>('19:00')
const notes = ref<string>('')
const draftPreOrders = ref<Record<string, number>>({})
const statusFilter = ref<'ALL' | ReservationRecord['status']>('ALL')
const formError = ref<string>('')

const normalizedRole = computed(() => (props.role || 'WAITER').toUpperCase())
const isWaiter = computed(() => normalizedRole.value === 'WAITER')
const pageEyebrow = computed(() =>
  isWaiter.value
    ? 'Nadira Cafe & Resto · Waitress Desk'
    : `Nadira Cafe & Resto · ${normalizedRole.value}`
)

const bookedTables = computed(() =>
  new Set(
    reservations.value
      .filter((r) => r.status !== 'Batal')
      .map((r) => r.tableCode)
  )
)

const preOrderSubtotal = computed(() =>
  menuCatalog.reduce((sum, item) => {
    const qty = draftPreOrders.value[item.id] ?? 0
    return sum + qty * item.price
  }, 0)
)

const filteredReservations = computed(() => {
  if (statusFilter.value === 'ALL') return reservations.value
  return reservations.value.filter((r) => r.status === statusFilter.value)
})

function resolveWaiterZone(tableCode: string): string {
  const num = Number(tableCode.replace('T-', ''))
  return num <= 15 ? 'Raka (T-01..T-15)' : 'Nadia (T-16..T-30)'
}

function setQty(menuId: string, delta: number): void {
  const current = draftPreOrders.value[menuId] ?? 0
  const next = Math.max(0, current + delta)
  draftPreOrders.value = {
    ...draftPreOrders.value,
    [menuId]: next,
  }
}

function formatIdr(value: number): string {
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(value)
}

function orderTotal(items: ReservationOrderItem[]): number {
  return items.reduce((sum, i) => sum + i.qty * i.price, 0)
}

function createReservation(): void {
  formError.value = ''
  const name = customerName.value.trim()
  if (!name) {
    formError.value = t('reservations.guestRequired')
    return
  }
  if (!guestCount.value || guestCount.value < 1) {
    formError.value = t('reservations.guestMinError')
    return
  }
  if (!arrivalTime.value) {
    formError.value = t('reservations.timeRequired')
    return
  }

  const preOrderItems: ReservationOrderItem[] = menuCatalog
    .filter((m) => (draftPreOrders.value[m.id] ?? 0) > 0)
    .map((m) => ({
      menuId: m.id,
      name: m.name,
      qty: draftPreOrders.value[m.id] ?? 0,
      price: m.price,
    }))

  const newRecord: ReservationRecord = {
    id: `RSV-${Date.now().toString().slice(-4)}`,
    tableCode: selectedTable.value,
    customerName: name,
    guestCount: guestCount.value,
    arrivalTime: arrivalTime.value,
    status: 'Dikonfirmasi',
    assignedWaiter: resolveWaiterZone(selectedTable.value),
    preOrderItems,
    notes: notes.value.trim() || undefined,
  }

  reservations.value = [newRecord, ...reservations.value]
  customerName.value = ''
  guestCount.value = 2
  notes.value = ''
  draftPreOrders.value = {}
}

function updateStatus(id: string, status: ReservationRecord['status']): void {
  reservations.value = reservations.value.map((r) =>
    r.id === id ? { ...r, status } : r
  )
}
</script>

<template>
  <section class="space-y-6">
    <!-- Banner Editorial -->
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-gradient-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-2">
        <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
          {{ pageEyebrow }}
        </p>
        <h2 class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]">
          {{ t('reservations.title') }}
        </h2>
        <div class="mt-1 h-[2px] w-16 rounded-full bg-[#C99A6B]" />
      </div>
    </div>

    <!-- Form Reservasi -->
    <form
      class="space-y-5 rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs"
      @submit.prevent="createReservation"
    >
      <div class="flex flex-wrap items-center justify-between gap-2 border-b border-stone-100 pb-3">
        <div>
          <h3 class="text-sm font-semibold text-stone-900">{{ t('reservations.newTitle') }}</h3>
          <p class="text-xs text-stone-500">
            {{ t('reservations.autoZonePrefix') }} <strong class="text-stone-800">{{ resolveWaiterZone(selectedTable) }}</strong>
          </p>
        </div>
        <span class="text-xs font-medium text-stone-500">
          {{ t('reservations.estimatePrefix') }} <strong class="tabular-nums text-stone-900">{{ formatIdr(preOrderSubtotal) }}</strong>
        </span>
      </div>

      <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <div>
          <label class="mb-1 block text-xs font-semibold text-stone-700">{{ t('reservations.tableLabel') }}</label>
          <select
            v-model="selectedTable"
            class="h-10 w-full rounded-lg border border-stone-300 bg-stone-50 px-3 text-xs font-semibold text-stone-900 outline-none focus:border-[#8C5828]"
          >
            <option v-for="tableCode in tableOptions" :key="tableCode" :value="tableCode">
            {{ t('reservations.tablePrefix') }} {{ tableCode }} {{ bookedTables.has(tableCode) ? t('reservations.bookedSuffix') : t('reservations.availableSuffix') }}
          </option>
          </select>
        </div>

        <div>
          <label class="mb-1 block text-xs font-semibold text-stone-700">{{ t('reservations.guestName') }}</label>
          <input
            v-model="customerName"
            type="text"
            :placeholder="t('reservations.guestPlaceholder')"
            class="h-10 w-full rounded-lg border border-stone-300 bg-white px-3 text-xs text-stone-900 outline-none focus:border-[#8C5828]"
          />
        </div>

        <div>
          <label class="mb-1 block text-xs font-semibold text-stone-700">{{ t('reservations.guestCount') }}</label>
          <input
            v-model.number="guestCount"
            type="number"
            min="1"
            max="30"
            class="h-10 w-full rounded-lg border border-stone-300 bg-white px-3 text-xs tabular-nums text-stone-900 outline-none focus:border-[#8C5828]"
          />
        </div>

        <div>
          <label class="mb-1 block text-xs font-semibold text-stone-700">{{ t('reservations.arrivalTime') }}</label>
          <input
            v-model="arrivalTime"
            type="time"
            class="h-10 w-full rounded-lg border border-stone-300 bg-white px-3 text-xs tabular-nums text-stone-900 outline-none focus:border-[#8C5828]"
          />
        </div>
      </div>

      <!-- Daftar Menu Pre-Order (Opsional) -->
      <div class="space-y-2.5 rounded-xl border border-stone-200/80 bg-[#FAF7F4] p-4">
        <div class="flex items-center justify-between">
          <p class="text-xs font-semibold text-stone-800">{{ t('reservations.preOrderList') }}</p>
          <span class="text-[11px] text-stone-500">{{ t('reservations.optionalOrderHint') }}</span>
        </div>

        <div class="grid grid-cols-1 gap-2.5 md:grid-cols-2 lg:grid-cols-3">
          <div
            v-for="item in menuCatalog"
            :key="item.id"
            class="flex items-center justify-between gap-2 rounded-lg border border-stone-200 bg-white px-3 py-2"
          >
            <div class="min-w-0">
              <p class="truncate text-xs font-semibold text-stone-900">{{ item.name }}</p>
              <p class="text-[11px] tabular-nums text-stone-500">
                {{ item.category }} · {{ formatIdr(item.price) }}
              </p>
            </div>
            <div class="flex items-center gap-1.5">
              <button
                type="button"
                class="h-7 w-7 rounded border border-stone-300 text-xs font-bold text-stone-700 hover:bg-stone-100"
                @click="setQty(item.id, -1)"
              >
                -
              </button>
              <span class="w-5 text-center text-xs font-semibold tabular-nums text-stone-900">
                {{ draftPreOrders[item.id] ?? 0 }}
              </span>
              <button
                type="button"
                class="h-7 w-7 rounded border border-stone-300 text-xs font-bold text-stone-700 hover:bg-stone-100"
                @click="setQty(item.id, 1)"
              >
                +
              </button>
            </div>
          </div>
        </div>
      </div>

      <div class="flex flex-wrap items-center justify-between gap-3">
        <input
          v-model="notes"
          type="text"
          :placeholder="t('reservations.notesPlaceholder')"
          class="h-10 min-w-[240px] flex-1 rounded-lg border border-stone-300 bg-white px-3 text-xs text-stone-900 outline-none focus:border-[#8C5828]"
        />
        <button
          type="submit"
          class="h-10 rounded-lg bg-[#1E1713] px-5 text-xs font-semibold text-white transition hover:bg-[#332720]"
        >
          {{ t('reservations.saveBtn') }}
        </button>
      </div>

      <p v-if="formError" class="text-xs font-medium text-rose-700">{{ formError }}</p>
    </form>

    <!-- Daftar Reservasi -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
      <div class="flex flex-wrap items-center justify-between gap-3 border-b border-stone-100 pb-3.5">
        <div>
          <h3 class="text-sm font-semibold text-stone-900">{{ t('reservations.listTitle') }}</h3>
          <p class="text-xs text-stone-500">{{ t('reservations.scheduledHint') }}</p>
        </div>

        <select
          v-model="statusFilter"
          class="h-8 rounded-lg border border-stone-200 bg-stone-50 px-2.5 text-xs font-medium text-stone-800 outline-none"
        >
          <option value="ALL">{{ t('reservations.allStatuses') }}</option>
          <option value="Menunggu">{{ translateDomainLabel('status', 'Menunggu', locale) }}</option>
          <option value="Dikonfirmasi">{{ translateDomainLabel('status', 'Dikonfirmasi', locale) }}</option>
          <option value="Check-In">Check-In</option>
          <option value="Batal">{{ t('reservations.cancel') }}</option>
        </select>
      </div>

      <div class="mt-3 overflow-x-auto">
        <table class="w-full text-left text-xs">
          <thead>
            <tr class="border-b border-stone-100 text-[11px] uppercase tracking-wider text-stone-400">
              <th class="py-2.5 pr-3 font-semibold">{{ t('reservations.colTable') }}</th>
              <th class="py-2.5 pr-3 font-semibold">{{ t('reservations.colGuestShort') }}</th>
              <th class="py-2.5 pr-3 font-semibold">{{ t('reservations.colGuestsShort') }}</th>
              <th class="py-2.5 pr-3 font-semibold">{{ t('reservations.colTime') }}</th>
              <th class="py-2.5 pr-3 font-semibold">Waitress</th>
              <th class="py-2.5 pr-3 font-semibold">Pre-Order</th>
              <th class="py-2.5 pr-3 font-semibold">{{ t('reservations.colStatus') }}</th>
              <th class="py-2.5 text-right font-semibold">{{ t('reservations.colAction') }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr v-for="row in filteredReservations" :key="row.id" class="text-stone-700">
              <td class="py-3 pr-3 font-mono font-bold text-stone-900">{{ row.tableCode }}</td>
              <td class="py-3 pr-3">
                <p class="font-semibold text-stone-900">{{ row.customerName }}</p>
                <p v-if="row.notes" class="text-[11px] text-stone-400">{{ formatSeedDescription(row.notes, locale) }}</p>
              </td>
              <td class="py-3 pr-3 tabular-nums">{{ row.guestCount  }} {{ t('reservations.guestUnit') }}</td>
              <td class="py-3 pr-3 font-mono tabular-nums">{{ row.arrivalTime }}</td>
              <td class="py-3 pr-3 text-stone-600">{{ row.assignedWaiter }}</td>
              <td class="py-3 pr-3">
                <template v-if="row.preOrderItems.length > 0">
                  <p class="text-stone-800">
                    {{ row.preOrderItems.map((i) => `${i.name} (x${i.qty})`).join(', ') }}
                  </p>
                  <p class="text-[11px] font-semibold tabular-nums text-[#8C5828]">
                    {{ formatIdr(orderTotal(row.preOrderItems)) }}
                  </p>
                </template>
                <span v-else class="text-stone-400">{{ t('reservations.none') }}</span>
              </td>
              <td class="py-3 pr-3">
                <span class="rounded-full border border-stone-200 bg-stone-50 px-2.5 py-0.5 text-[11px] font-semibold text-stone-800">
                  {{ formatReservationStatus(row.status, locale) }}
                </span>
              </td>
              <td class="py-3 text-right">
                <div class="inline-flex gap-1.5">
                  <button
                    type="button"
                    class="rounded border border-stone-300 px-2 py-1 text-[11px] font-semibold text-stone-800 hover:bg-stone-100"
                    @click="updateStatus(row.id, 'Check-In')"
                  >
                    Check-In
                  </button>
                  <button
                    type="button"
                    class="rounded border border-rose-200 px-2 py-1 text-[11px] font-semibold text-rose-700 hover:bg-rose-50"
                    @click="updateStatus(row.id, 'Batal')"
                  >
                    {{ t('reservations.cancel') }}
                  </button>
                </div>
              </td>
            </tr>
            <tr v-if="filteredReservations.length === 0">
              <td colspan="8" class="py-8 text-center text-stone-400">
                {{ t('reservations.emptyStatus') }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </section>
</template>