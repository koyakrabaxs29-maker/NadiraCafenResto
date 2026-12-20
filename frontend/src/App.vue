<!-- [Oultra29] App.vue — Nadira Cafe Sore/Malam dengan akun Kitchen dan Bar terpisah -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t } = useI18n()
import { computed, ref, watch } from 'vue'
import PosSideShell from './components/layout/PosSideShell.vue'
import { ROLE_NAV, normalizeRole } from './config/roleNav'
import OwnerOverviewView from './components/views/owner/OwnerOverviewView.vue'
import OwnerLedgerView from './components/views/owner/OwnerLedgerView.vue'
import ReservationView from './components/views/reservations/ReservationView.vue'
import OwnerMenuManagerView from './components/views/owner/OwnerMenuManagerView.vue'
import OwnerStaffShiftView from './components/views/owner/OwnerStaffShiftView.vue'
import OwnerRefundAuditView from './components/views/owner/OwnerRefundAuditView.vue'
import DevDiagnosticsView from './components/views/DevDiagnosticsView.vue'
import RefundActionPanel from './components/refunds/RefundActionPanel.vue'
import RefundConfirmModal from './components/refunds/RefundConfirmModal.vue'
import TablesFloorView from './components/views/TablesFloorView.vue'
import MenuCatalogView from './components/views/MenuCatalogView.vue'
import { selectWaiterTable } from './services/waiterTableSession'
import StationQueueView from './components/views/StationQueueView.vue'
import { getFallbackOpsSnapshot, submitRefundIdempotent } from './services/nadiraApi'
import type {
  CafeTable,
  KitchenTicket,
  NavSectionId,
  RefundOrderSummary,
  RefundOutcomeResult,
  RefundSubmitPayload,
  StaffRole,
  TableState,
} from './types/nadira'

const section = ref<NavSectionId | 'reservations'>('owner-overview')
const role = ref<StaffRole>('OWNER')
const activeCategory = ref<'All' | 'Coffee' | 'Resto' | 'Pastry'>('All')
const ops = ref(getFallbackOpsSnapshot())

const staffRoster = [
  { name: 'Raka', role: 'WAITER' as StaffRole, shift: '15:00-23:00', area: 'T-01..T-15' },
  { name: 'Nadia', role: 'WAITER' as StaffRole, shift: '15:00-23:00', area: 'T-16..T-30' },
  { name: 'Bima', role: 'KASIR' as StaffRole, shift: '15:00-23:00', area: 'POS & Refund' },
  { name: 'Sari', role: 'KITCHEN' as StaffRole, shift: '15:00-23:00', area: 'Dapur (Terpisah)' },
  { name: 'Aldi', role: 'BAR' as StaffRole, shift: '15:00-23:00', area: 'Bar (Terpisah)' },
]

const zones: Array<'Indoor' | 'Bar' | 'Terrace'> = ['Indoor', 'Bar', 'Terrace']
const waiters = ['Raka', 'Nadia', 'Deni']

const tables = ref<CafeTable[]>(
  Array.from({ length: 30 }, (_, idx) => {
    const n = idx + 1
    const code = `T-${String(n).padStart(2, '0')}`
    const zone = zones[idx % zones.length]
    const state: TableState =
      n === 4 ? 'OCCUPIED' : n === 2 ? 'BILL_REQUESTED' : n === 11 ? 'REFUND_HOLD' : n % 4 === 0 ? 'OCCUPIED' : 'AVAILABLE'
    return {
      id: `tbl-${n}`,
      code,
      zone,
      seats: n % 6 === 0 ? 6 : n % 2 === 0 ? 4 : 2,
      extraSeats: 0,
      isExtra: false,
      mergedGroupId: null,
      state,
      activeOrderId: n === 4 ? 'ord-042' : n === 2 ? 'ord-040' : undefined,
      waiterName: waiters[idx % waiters.length],
      subtotal: state === 'AVAILABLE' ? 0 : 45000 + (n % 5) * 20000,
    }
  }),
)

const extraCounter = ref<number>(1)
const mergeCounter = ref<number>(1)

const tickets = ref<KitchenTicket[]>([
  { id: 'tk-1', orderNumber: 'ORD-20261219-042', tableCode: 'T-04', station: 'BAR', itemsSummary: '2x Caramel Latte, 1x Matcha Frappe', status: 'PREPARING', elapsedMin: 6 },
  { id: 'tk-2', orderNumber: 'ORD-20261219-041', tableCode: 'T-09', station: 'KITCHEN', itemsSummary: '1x Chicken Wings, 1x Nasi Goreng', status: 'QUEUED', elapsedMin: 3 },
  { id: 'tk-3', orderNumber: 'ORD-20261219-040', tableCode: 'T-02', station: 'BAR', itemsSummary: '2x Kopi Susu Gula Aren, 1x Cold Brew', status: 'READY', elapsedMin: 12 },
  { id: 'tk-4', orderNumber: 'ORD-20261219-043', tableCode: 'T-12', station: 'KITCHEN', itemsSummary: '2x Butter Croissant Panggang, 1x Pasta', status: 'PREPARING', elapsedMin: 9 },
])

const orders = ref<RefundOrderSummary[]>([
  { id: 'ord-042', orderNumber: 'ORD-20261219-042', tableLabel: 'T-04 · Indoor', totalAmount: 85000, status: 'PAID', hasActiveLedger: true },
  { id: 'ord-041', orderNumber: 'ORD-20261219-041', tableLabel: 'T-09 · Terrace', totalAmount: 42000, status: 'IN_PROGRESS', hasActiveLedger: true },
  { id: 'ord-040', orderNumber: 'ORD-20261219-040', tableLabel: 'T-02 · Bar', totalAmount: 110000, status: 'REFUNDED', hasActiveLedger: false },
])

const menuTiles = [
  { id: 'm1', name: 'Caramel Latte', category: 'Coffee', price: 28000, stock: 64, accent: 'from-[#5A3A26] to-[#241914]' },
  { id: 'm2', name: 'Chicken Wings', category: 'Resto', price: 32000, stock: 29, accent: 'from-[#7A4929] to-[#362217]' },
  { id: 'm3', name: 'Matcha Frappe', category: 'Coffee', price: 30000, stock: 41, accent: 'from-[#2A5440] to-[#162C22]' },
  { id: 'm4', name: 'Butter Croissant', category: 'Pastry', price: 22000, stock: 18, accent: 'from-[#8A5D38] to-[#3E2A1C]' },
  { id: 'm5', name: 'Nasi Goreng Nadira', category: 'Resto', price: 36000, stock: 24, accent: 'from-[#6D2E29] to-[#281514]' },
  { id: 'm6', name: 'Choco Doughnut', category: 'Pastry', price: 19000, stock: 35, accent: 'from-[#423228] to-[#1C1410]' },
]

const filteredTiles = computed(() =>
  activeCategory.value === 'All' ? menuTiles : menuTiles.filter((t) => t.category === activeCategory.value),
)

const selectedOrderId = ref<string>('ord-042')
const outcome = ref<RefundOutcomeResult | null>(null)
const pendingPayload = ref<RefundSubmitPayload | null>(null)
const confirmOpen = ref<boolean>(false)
const submitting = ref<boolean>(false)

const selectedOrder = computed(() => orders.value.find((o) => o.id === selectedOrderId.value) ?? null)

const taxPreview = computed(() => {
  const base = selectedOrder.value?.totalAmount ?? 0
  const pajak = Math.round(base * 0.1)
  return { base, pajak, grand: base + pajak }
})

watch(role, (nextRole) => {
  if (nextRole === 'CHEF') {
    section.value = 'kitchen-queue'
  } else if (nextRole === 'BARISTA') {
    section.value = 'bar-queue'
  } else if (nextRole === 'WAITER' && section.value === 'pos-refund') {
    section.value = 'tables-floor'
  }
})

function cycleTableState(tableId: string): void {
  const orderStates: TableState[] = ['AVAILABLE', 'OCCUPIED', 'BILL_REQUESTED', 'REFUND_HOLD']
  const tbl = tables.value.find((t) => t.id === tableId)
  if (!tbl) return
  const next = orderStates[(orderStates.indexOf(tbl.state) + 1) % orderStates.length]
  tbl.state = next
  if (next === 'AVAILABLE') tbl.subtotal = 0
  else if (tbl.subtotal === 0) tbl.subtotal = 65000
}

function handleSelectTable(tbl: CafeTable): void {
  const anyTbl = tbl as unknown as Record<string, unknown>
  if (typeof anyTbl.activeOrderId === 'string' && anyTbl.activeOrderId) {
    selectedOrderId.value = anyTbl.activeOrderId
  }
  if (role.value === 'WAITER') {
    const label = String(anyTbl.code ?? anyTbl.label ?? anyTbl.name ?? tbl.id)
    const zone = typeof anyTbl.zone === 'string' ? anyTbl.zone : undefined
    const mergedIds = Array.isArray(anyTbl.mergedTableIds) ? (anyTbl.mergedTableIds as string[]) : undefined
    selectWaiterTable({ id: tbl.id, label, zone, mergedIds }, true)
    ;(section as { value: string }).value = 'menu-catalog'
    return
  }
  cycleTableState(tbl.id)
}

function handleCatalogOrderSubmitted(payload: { tableId: string; total: number; count: number }): void {
  const idx = tables.value.findIndex((t) => t.id === payload.tableId)
  if (idx !== -1) {
    const currentTable = tables.value[idx]
    const nextSubtotal = (Number(currentTable.subtotal) || 0) + (Number(payload.total) || 0)
    const nextCount = (Number(currentTable.openOrderCount) || 0) + (Number(payload.count) || 0)
    tables.value[idx] = {
      ...currentTable,
      state: currentTable.state === 'AVAILABLE' ? 'OCCUPIED' : currentTable.state,
      subtotal: nextSubtotal,
      openOrderCount: nextCount,
    }
  }
  ;(section as { value: string }).value = 'tables-floor'
}

function mergeTables(tableIds: string[]): void {
  const groupCode = `GRP-${String(mergeCounter.value).padStart(2, '0')}`
  mergeCounter.value += 1
  const targets = tables.value.filter((t) => tableIds.includes(t.id))
  const combinedSubtotal = targets.reduce((sum, t) => sum + t.subtotal, 0)
  for (const t of targets) {
    t.mergedGroupId = groupCode
    t.state = 'OCCUPIED'
    t.subtotal = combinedSubtotal
  }
}

function unmergeGroup(groupId: string): void {
  for (const t of tables.value) {
    if (t.mergedGroupId === groupId) {
      t.mergedGroupId = null
    }
  }
}

function addExtraTable(seats: number): void {
  const n = extraCounter.value
  extraCounter.value += 1
  tables.value.push({
    id: `tbl-extra-${Date.now()}-${n}`,
    code: `EX-${String(n).padStart(2, '0')}`,
    zone: 'Extra',
    seats,
    extraSeats: 0,
    isExtra: true,
    mergedGroupId: null,
    state: 'OCCUPIED',
    waiterName: 'Raka',
    subtotal: 0,
  })
}

function removeExtraTable(tableId: string): void {
  tables.value = tables.value.filter((t) => !(t.id === tableId && t.isExtra))
}

function adjustExtraSeats(tableId: string, delta: number): void {
  const tbl = tables.value.find((t) => t.id === tableId && t.isExtra)
  if (!tbl) return
  tbl.seats = Math.max(1, tbl.seats + delta)
}

function advanceTicket(ticketId: string): void {
  const tk = tickets.value.find((t) => t.id === ticketId)
  if (!tk) return
  if (tk.status === 'QUEUED') tk.status = 'PREPARING'
  else if (tk.status === 'PREPARING') tk.status = 'READY'
  else tickets.value = tickets.value.filter((t) => t.id !== ticketId)
}

function onRequestConfirm(payload: RefundSubmitPayload): void {
  pendingPayload.value = payload
  confirmOpen.value = true
}

async function onConfirmRefund(payload: RefundSubmitPayload): Promise<void> {
  submitting.value = true
  try {
    outcome.value = await submitRefundIdempotent(payload)
  } catch {
    outcome.value = {
      status: 'error',
      httpStatus: 501,
      message: 'Endpoint /api/pos/orders/:orderId/refund belum merespons di :3000. Gunakan simulasi di bawah untuk uji UI.',
    }
  } finally {
    submitting.value = false
    confirmOpen.value = false
  }
}

function applySimulation(mode: 'fresh' | 'replay' | 'conflict' | 'not-found'): void {
  const ord = selectedOrder.value
  if (!ord) return
  if (mode === 'fresh') outcome.value = { status: 'fresh', httpStatus: 201, message: `Refund baru ${ord.orderNumber}.`, refundId: 'ref-901' }
  else if (mode === 'replay') outcome.value = { status: 'replay', httpStatus: 200, message: `Replay idempoten ${ord.orderNumber}.`, processedAt: '20:00:44 WIB' }
  else if (mode === 'conflict') outcome.value = { status: 'error', httpStatus: 409, message: 'Lock IN_PROGRESS aktif.' }
  else outcome.value = { status: 'error', httpStatus: 404, message: 'Order tidak ditemukan.' }
}

</script>

<template>
  <PosSideShell
    v-model:active-section="section"
    v-model:active-role="role"
    :api-healthy="ops.apiHealthy"
    :backup-age-label="ops.backupAgeLabel"
    :overall-level="ops.overallLevel"
    :seed-count="ops.seedCount"
    :closeout-status="ops.closeoutStatus"
    @open-quick-refund="section = 'pos-refund'"
  >
    
    <div v-if="section === 'pos-refund' && (role === 'OWNER' || role === 'CASHIER' || role === 'WAITER')" class="space-y-3">
      <div class="grid gap-3 xl:grid-cols-12">
        <section class="flex flex-col overflow-hidden rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] shadow-sm xl:col-span-5">
          <div class="flex items-center justify-between border-b border-[#E7DDD2] bg-[#EFE7DE] px-3.5 py-2.5">
            <div>
              <p class="text-[11px] font-bold uppercase tracking-wider text-[#8A5D38]">Active Ticket</p>
              <h2 class="text-sm font-bold text-[#241914]">{{ t('app.queueAndOrder') }}</h2>
            </div>
            <span class="rounded bg-[#241914] px-2 py-0.5 font-mono text-[11px] font-semibold text-[#F6E7D7]">
              {{ orders.length }} ORDERS
            </span>
          </div>

          <div class="divide-y divide-[#EAE0D5] bg-white">
            <button
              v-for="ord in orders"
              :key="ord.id"
              type="button"
              class="flex w-full items-center justify-between px-3.5 py-2.5 text-left transition"
              :class="ord.id === selectedOrderId ? 'bg-[#F6ECE1] ring-1 ring-inset ring-[#C89B6E]' : 'hover:bg-[#FAF7F4]'"
              @click="selectedOrderId = ord.id"
            >
              <div>
                <p class="font-mono text-xs font-bold text-[#241914]">{{ ord.orderNumber }}</p>
                <p class="text-[11px] text-[#7A6250]">{{ ord.tableLabel }}</p>
              </div>
              <div class="text-right">
                <p class="font-mono text-xs font-bold tabular-nums text-[#241914]">
                  Rp {{ ord.totalAmount.toLocaleString('id-ID') }}
                </p>
                <span class="rounded bg-[#EFE7DE] px-1.5 py-0.5 font-mono text-[10px] font-semibold text-[#4A3528]">
                  {{ ord.status }}
                </span>
              </div>
            </button>
          </div>

          <div class="mt-auto border-t border-[#E7DDD2] bg-[#EFE7DE]/70 p-3.5 text-xs">
            <div class="flex justify-between py-0.5 text-[#5A4435]">
              <span>Subtotal Order</span>
              <span class="font-mono tabular-nums">Rp {{ taxPreview.base.toLocaleString('id-ID') }}</span>
            </div>
            <div class="flex justify-between py-0.5 text-[#5A4435]">
              <span>Pajak Referensi (10%)</span>
              <span class="font-mono tabular-nums">Rp {{ taxPreview.pajak.toLocaleString('id-ID') }}</span>
            </div>
            <div class="mt-2 flex items-center justify-between rounded-lg bg-[#241914] px-3 py-2 text-[#F6E7D7]">
              <span class="text-xs font-bold uppercase">Total Acuan</span>
              <span class="font-mono text-base font-extrabold tabular-nums">
                Rp {{ taxPreview.grand.toLocaleString('id-ID') }}
              </span>
            </div>
          </div>
        </section>

        <div class="space-y-3 xl:col-span-7">
          <section class="rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] p-3 shadow-sm">
            <div class="mb-2.5 flex flex-wrap items-center justify-between gap-2">
              <h2 class="text-xs font-bold uppercase tracking-wider text-[#4A3528]">{{ t('app.posCatalog') }}</h2>
              <div class="flex gap-1">
                <button
                  v-for="cat in (['All', 'Coffee', 'Resto', 'Pastry'] as const)"
                  :key="cat"
                  type="button"
                  class="rounded-md px-2.5 py-1 text-xs font-semibold"
                  :class="activeCategory === cat ? 'bg-[#241914] text-[#F6E7D7]' : 'bg-[#EFE7DE] text-[#4A3528] hover:bg-[#E4D8CA]'"
                  @click="activeCategory = cat"
                >
                  {{ cat }}
                </button>
              </div>
            </div>

            <div class="grid grid-cols-2 gap-2.5 sm:grid-cols-3">
              <div
                v-for="tile in filteredTiles"
                :key="tile.id"
                class="overflow-hidden rounded-xl border border-[#DFD4C8] bg-white"
              >
                <div class="flex h-16 items-end bg-gradient-to-br p-2 text-[#F6E7D7]" :class="tile.accent">
                  <span class="rounded bg-black/40 px-1.5 py-0.5 font-mono text-[10px]">{{ tile.category }}</span>
                </div>
                <div class="p-2">
                  <p class="truncate text-xs font-bold text-[#241914]">{{ tile.name }}</p>
                  <div class="mt-1 flex items-center justify-between font-mono text-[11px]">
                    <span class="text-[#8F7865]">stk {{ tile.stock }}</span>
                    <span class="font-bold text-[#8A5D38]">{{ tile.price.toLocaleString('id-ID') }}</span>
                  </div>
                </div>
              </div>
            </div>
          </section>

          <RefundActionPanel
            :order="selectedOrder"
            :outcome="outcome"
            @request-confirm="onRequestConfirm"
            @inspect-ledger="section = 'tables-floor'"
          />

          <section class="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] px-3.5 py-2.5 text-xs shadow-sm">
            <span class="font-mono text-[#7A6250]">Simulasi State UI:</span>
            <div class="flex flex-wrap gap-1.5">
              <button type="button" class="rounded-md bg-[#EBF3EE] px-2.5 py-1 font-mono font-semibold text-[#1E4D36] hover:bg-[#DCEBE2]" @click="applySimulation('fresh')">FRESH 201</button>
              <button type="button" class="rounded-md bg-[#E5EFF5] px-2.5 py-1 font-mono font-semibold text-[#1D4E6B] hover:bg-[#D5E6F0]" @click="applySimulation('replay')">REPLAY 200</button>
              <button type="button" class="rounded-md bg-[#F4E7DA] px-2.5 py-1 font-mono font-semibold text-[#5C3A1E] hover:bg-[#EAD6C3]" @click="applySimulation('conflict')">LOCK 409</button>
              <button type="button" class="rounded-md bg-[#F7E6E8] px-2.5 py-1 font-mono font-semibold text-[#6E1F2A] hover:bg-[#EED3D7]" @click="applySimulation('not-found')">ERR 404</button>
            </div>
          </section>
        </div>
      </div>
    </div>

        <MenuCatalogView
      v-else-if="(section as string) === 'menu-catalog'"
      :active-role="role"
      @back-to-tables="section = 'tables-floor'"
      @order-submitted="handleCatalogOrderSubmitted"
    />
    <TablesFloorView
      v-else-if="section === 'tables-floor' && role !== 'CHEF' && role !== 'BARISTA'"
      :tables="tables"
      :active-role="role"
      @select-table="handleSelectTable"
      @cycle-state="cycleTableState"
      @merge-tables="mergeTables"
      @unmerge-group="unmergeGroup"
      @add-extra-table="addExtraTable"
      @remove-extra-table="removeExtraTable"
      @adjust-extra-seats="adjustExtraSeats"
    />

    <StationQueueView
      v-else-if="section === 'kitchen-queue' && role !== 'BARISTA'"
      station="KITCHEN"
      :tickets="tickets"
      :active-role="role"
      @advance-ticket="advanceTicket"
    />

    <StationQueueView
      v-else-if="section === 'bar-queue' && role !== 'CHEF' && role !== 'DEVELOPER'"
      station="BAR"
      :tickets="tickets"
      :active-role="role"
      @advance-ticket="advanceTicket"
    />
    <!-- [Oultra29] Workspace khusus Owner & Developer -->
    <OwnerOverviewView
      v-if="section === 'owner-overview' && role === 'OWNER'"
      :role="role"
      :order-count="orders.length"
      :api-status-label="ops.apiHealthy ? 'API OK' : 'API OFFLINE'"
      @navigate="(target) => { section = target as typeof section.value }"
    />

    <OwnerLedgerView
      v-else-if="(section === 'owner-ledger' || section === 'owner-refund-audit') && (role === 'OWNER' || role === 'CASHIER')"
      :role="role"
    />
      <ReservationView
        v-else-if="section === 'reservations' && (role === 'WAITER' || role === 'OWNER')"
        :role="role"
      />

    <MenuCatalogView
      v-else-if="section === 'owner-menu' && role === 'OWNER'"
      active-role="OWNER"
      @back-to-tables="section = 'owner-overview'"
    />

    <OwnerStaffShiftView
      v-else-if="section === 'owner-staff' && role === 'OWNER'"
      :role="role"
    />

    <OwnerRefundAuditView
      v-else-if="section === 'owner-refund-audit' && (role === 'OWNER' || role === 'DEVELOPER')"
      :role="role"
    />

    <DevDiagnosticsView
      v-else-if="section === 'dev-diagnostics' && role === 'DEVELOPER'"
      :role="role"
      auth-mode="dev-switcher"
    />
    <!-- [Oultra29] Fallback view -->
    <div v-else class="rounded-xl border border-[#DFD4C8] bg-white p-5 text-sm text-[#4A3528]">
      Tampilan tidak tersedia untuk peran <strong>{{ role }}</strong> pada bagian <code>{{ section }}</code>.
    </div>



    <RefundConfirmModal
      :open="confirmOpen"
      :order="selectedOrder"
      :idempotency-key="pendingPayload?.idempotencyKey ?? ''"
      :reason="pendingPayload?.reason ?? ''"
      :submitting="submitting"
      @cancel="confirmOpen = false"
      @confirm="onConfirmRefund"
    />
  </PosSideShell>
</template>
