<!-- PosSideShell.vue — Burger Drawer dengan akun CHEF dan BARISTA terpisah -->
<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import type { NavSectionId, StaffRole, ThresholdLevel } from '../../types/nadira'

const props = withDefaults(
  defineProps<{
    activeSection?: NavSectionId
    activeRole?: StaffRole
    apiHealthy?: boolean
    backupAgeLabel?: string
    overallLevel?: ThresholdLevel
    seedCount?: number
    closeoutStatus?: 'CLOSED' | 'HOLD_REVIEW'
  }>(),
  {
    activeSection: 'pos-refund',
    activeRole: 'OWNER',
    apiHealthy: true,
    backupAgeLabel: '0.7h OK',
    overallLevel: 'OK',
    seedCount: 6,
    closeoutStatus: 'CLOSED',
  },
)

const emit = defineEmits<{
  (e: 'update:activeSection', section: NavSectionId): void
  (e: 'update:activeRole', role: StaffRole): void
  (e: 'open-quick-refund'): void
}>()

const drawerOpen = ref<boolean>(false)

const roleMeta: Record<StaffRole, { label: string; allowed: NavSectionId[] }> = {
  OWNER: {
    label: 'Owner',
    allowed: ['owner-overview', 'owner-ledger', 'owner-menu', 'owner-staff', 'owner-refund-audit', 'pos-refund', 'tables-floor', 'bar-queue', 'kitchen-queue'],
  },
  CASHIER: {
    label: 'CASHIER',
    allowed: ['pos-refund', 'tables-floor', 'kitchen-queue', 'bar-queue'],
  },
  WAITER: {
    label: 'Waiter',
    allowed: ['tables-floor', 'pos-refund', 'kitchen-queue', 'bar-queue'],
  },
  CHEF: {
    label: 'Dapur (CHEF)',
    allowed: ['kitchen-queue'],
  },
  BARISTA: {
    label: 'BARISTA',
    allowed: ['bar-queue'],
  },
    DEVELOPER: {
      label: 'Developer (Break-Glass)',
      allowed: ['dev-diagnostics', 'ops-thresholds', 'owner-refund-audit'],
    },
}

const allNavItems = computed<Array<{ id: NavSectionId; label: string; hint?: string; badge?: string }>>(() => [
  { id: 'owner-overview', label: 'Ringkasan Owner' },
  { id: 'owner-ledger', label: 'Rekap & Pengeluaran' },
  { id: 'owner-menu', label: 'Manajemen Menu' },
  { id: 'owner-staff', label: 'Manajemen Staf' },
  { id: 'owner-refund-audit', label: 'Audit Refund' },
  { id: 'dev-diagnostics', label: 'Diagnostik & RBAC' },
  { id: 'pos-refund' as const, label: 'CASHIER & Refund', hint: 'Struk, katalog, lock & replay', badge: 'LIVE' },
  { id: 'tables-floor' as const, label: 'Denah 30 Meja', hint: 'T-01 s.d. T-30, gabung & extra', badge: '30+' },
  { id: 'kitchen-queue' as const, label: 'Antrean Dapur', hint: 'Akun CHEF · area masak', badge: 'KIT' },
  { id: 'bar-queue' as const, label: 'Antrean BARISTA', hint: 'Akun BARISTA · area kopi & racik', badge: 'BARISTA' },
])


// [Oultra29] Daftar tab khusus workspace Owner
const ownerNavItems: Array<{ id: NavSectionId; label: string; hint?: string; badge?: string }> = [
  { id: 'owner-overview', label: 'Ringkasan Owner' },
  { id: 'owner-ledger', label: 'Rekap & Pengeluaran' },
  { id: 'owner-menu', label: 'Katalog Menu' },
  { id: 'owner-staff', label: 'Manajemen Staf' },
  { id: 'owner-refund-audit', label: 'Audit Refund' },
]
const visibleNavItems = computed<Array<{ id: NavSectionId; label: string; hint?: string; badge?: string }>>(() => {
  const allowed = roleMeta[props.activeRole].allowed
  const base = allNavItems.value.filter((item) => allowed.includes(item.id))
  const merged = props.activeRole === 'OWNER' ? [...ownerNavItems, ...base] : base
  const seen = new Set<NavSectionId>()
  return merged.filter((item) => {
    if (seen.has(item.id)) return false
    seen.add(item.id)
    return true
  })
})

function choose(id: NavSectionId): void {
  emit('update:activeSection', id)
  drawerOpen.value = false
}

function onKeyDown(e: KeyboardEvent): void {
  if (e.key === 'Escape' && drawerOpen.value) drawerOpen.value = false
}

watch(drawerOpen, (open) => {
  if (open) window.addEventListener('keydown', onKeyDown)
  else window.removeEventListener('keydown', onKeyDown)
})

onBeforeUnmount(() => window.removeEventListener('keydown', onKeyDown))
</script>

<template>
  <div class="flex min-h-screen flex-col bg-[#F4EFEA] text-[#241914]">
    <header class="sticky top-0 z-30 flex h-12 items-center justify-between gap-2 border-b border-[#3D2A20] bg-[#241914] px-3 text-[#F5EFEA]">
      <div class="flex min-w-0 items-center gap-2">
        <button
          type="button"
          class="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-[#5A4032] bg-[#33231B] hover:bg-[#442F24]"
          aria-label="Buka menu navigasi"
          @click="drawerOpen = true"
        >
          <span class="flex flex-col gap-1">
            <span class="block h-0.5 w-4 bg-[#EAD8C8]" />
            <span class="block h-0.5 w-4 bg-[#EAD8C8]" />
            <span class="block h-0.5 w-4 bg-[#EAD8C8]" />
          </span>
        </button>

        <span class="truncate text-sm font-bold tracking-tight text-[#F6E7D7]">Nadira Cafe</span>
        <span class="hidden rounded bg-[#36251D] px-1.5 py-0.5 font-mono text-[10px] text-[#D8B89A] sm:inline">
          SHIFT SORE · :3000
        </span>

        <nav class="ml-1 hidden items-center gap-1 xl:flex">
          <button
            v-for="item in visibleNavItems"
            :key="item.id"
            type="button"
            class="rounded-md px-2.5 py-1 text-xs font-semibold transition"
            :class="activeSection === item.id ? 'bg-[#C89B6E] text-[#1D130E]' : 'text-[#DFCFC0] hover:bg-[#36251D]'"
            @click="choose(item.id)"
          >
            {{ item.label }}
          </button>
        </nav>
      </div>

      <div class="flex shrink-0 items-center gap-2">
        <label class="sr-only" for="role-select">Akun aktif</label>
        <select
          id="role-select"
          :value="activeRole"
          class="rounded-md border border-[#5A4032] bg-[#33231B] px-2 py-1 font-mono text-[11px] font-semibold text-[#F6E7D7]"
          @change="emit('update:activeRole', ($event.target as HTMLSelectElement).value as StaffRole)"
        >
          <option value="OWNER">Akun: Owner</option>
          <option value="CASHIER">Akun: CASHIER</option>
          <option value="WAITER">Akun: Waiter</option>
          <option value="CHEF">Akun: CHEF (Dapur)</option>
          <option value="BARISTA">Akun: BARISTA</option>
        </select>

        <span class="hidden rounded-full bg-emerald-950/80 px-2 py-0.5 font-mono text-[11px] font-semibold text-emerald-300 ring-1 ring-emerald-700/60 sm:inline">
          {{ apiHealthy ? 'API OK' : 'DOWN' }}
        </span>
        <span class="hidden rounded bg-[#33231B] px-2 py-0.5 font-mono text-[11px] text-[#D8B89A] md:inline">
          {{ backupAgeLabel }}
        </span>
        <button
          v-if="activeRole === 'OWNER' || activeRole === 'CASHIER'"
          type="button"
          class="rounded-md bg-[#9A6B43] px-2.5 py-1 text-xs font-semibold text-[#FFF9F3] hover:bg-[#825835]"
          @click="emit('open-quick-refund')"
        >
          Refund
        </button>
      </div>
    </header>

    <Teleport to="body">
      <div
        v-if="drawerOpen"
        class="fixed inset-0 z-50 flex bg-black/65 backdrop-blur-[1px]"
        @click.self="drawerOpen = false"
      >
        <aside class="flex h-full w-72 max-w-[85vw] flex-col border-r border-[#3D2A20] bg-[#241914] text-[#F5EFEA] shadow-2xl">
          <div class="flex items-center justify-between border-b border-[#3D2A20] px-4 py-3.5">
            <div>
              <p class="text-sm font-bold text-[#F6E7D7]">Nadira Cafe &amp; Resto</p>
              <p class="font-mono text-[11px] text-[#B89F88]">Akun: {{ roleMeta[activeRole].label }} · :3000</p>
            </div>
            <button
              type="button"
              class="flex h-9 w-9 items-center justify-center rounded-lg border border-[#5A4032] bg-[#33231B] hover:bg-[#442F24]"
              aria-label="Tutup menu navigasi"
              @click="drawerOpen = false"
            >
              <span class="flex flex-col gap-1">
                <span class="block h-0.5 w-4 bg-[#EAD8C8]" />
                <span class="block h-0.5 w-4 bg-[#EAD8C8]" />
                <span class="block h-0.5 w-4 bg-[#EAD8C8]" />
              </span>
            </button>
          </div>

          <div class="flex-1 space-y-1.5 p-3">
            <button
              v-for="item in visibleNavItems"
              :key="item.id"
              type="button"
              class="flex w-full items-center justify-between rounded-xl px-3 py-2.5 text-left transition"
              :class="activeSection === item.id ? 'bg-[#9A6B43]/30 text-[#FFF5EA] ring-1 ring-[#C89B6E]/60' : 'text-[#D6C5B5] hover:bg-[#33231B]'"
              @click="choose(item.id)"
            >
              <div>
                <p class="text-sm font-semibold">{{ item.label }}</p>
                <p class="text-[11px] text-[#9E8773]">{{ item.hint }}</p>
              </div>
              <span class="rounded-full bg-[#19110D] px-2 py-0.5 font-mono text-[10px] text-[#E5C5A3]">
                {{ item.badge }}
              </span>
            </button>
          </div>

          <div class="border-t border-[#3D2A20] p-3">
            <div class="rounded-xl bg-[#19110D] p-3 text-xs">
              <p class="font-semibold text-[#E5C5A3]">Seed Protected ({{ seedCount }})</p>
              <p class="mt-0.5 text-[11px] text-[#9E8773]">order_id = null dikunci dari refund.</p>
            </div>
          </div>
        </aside>
      </div>
    </Teleport>

    <main class="min-w-0 flex-1 p-3">
      <slot />
    </main>
  </div>
</template>
