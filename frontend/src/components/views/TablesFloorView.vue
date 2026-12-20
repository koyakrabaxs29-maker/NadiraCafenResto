<!-- [Oultra29] TablesFloorView.vue — Denah 30 Meja + Gabung Meja + Meja Extra -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t } = useI18n()
import { computed, ref } from 'vue'
import type { CafeTable, StaffRole, TableState } from '../../types/nadira'

const props = defineProps<{
  tables: CafeTable[]
  activeRole: StaffRole
}>()

const emit = defineEmits<{
  (e: 'select-table', table: CafeTable): void
  (e: 'cycle-state', tableId: string): void
  (e: 'merge-tables', tableIds: string[]): void
  (e: 'unmerge-group', groupId: string): void
  (e: 'add-extra-table', seats: number): void
  (e: 'remove-extra-table', tableId: string): void
  (e: 'adjust-extra-seats', tableId: string, delta: number): void
}>()

const zoneFilter = ref<'ALL' | 'Indoor' | 'BARISTA' | 'Terrace' | 'Extra'>('ALL')
const stateFilter = ref<'ALL' | TableState>('ALL')
const mergeMode = ref<boolean>(false)
const selectedIds = ref<string[]>([])
const extraSeatsInput = ref<number>(4)

const filteredTables = computed(() =>
  props.tables.filter((t) => {
    const zoneOk = zoneFilter.value === 'ALL' || t.zone === zoneFilter.value
    const stateOk = stateFilter.value === 'ALL' || t.state === stateFilter.value
    return zoneOk && stateOk
  }),
)

const counts = computed(() => ({
  total: props.tables.length,
  extra: props.tables.filter((t) => t.isExtra).length,
  mergedGroups: new Set(props.tables.map((t) => t.mergedGroupId).filter((g): g is string => Boolean(g))).size,
  available: props.tables.filter((t) => t.state === 'AVAILABLE').length,
  occupied: props.tables.filter((t) => t.state === 'OCCUPIED').length,
  bill: props.tables.filter((t) => t.state === 'BILL_REQUESTED').length,
  hold: props.tables.filter((t) => t.state === 'REFUND_HOLD').length,
}))

function toggleMergeMode(): void {
  mergeMode.value = !mergeMode.value
  if (!mergeMode.value) selectedIds.value = []
}

function handleCardClick(tbl: CafeTable): void {
  if (mergeMode.value) {
    if (selectedIds.value.includes(tbl.id)) {
      selectedIds.value = selectedIds.value.filter((id) => id !== tbl.id)
    } else {
      selectedIds.value = [...selectedIds.value, tbl.id]
    }
    return
  }
  emit('select-table', tbl)
}

function confirmMerge(): void {
  if (selectedIds.value.length < 2) return
  emit('merge-tables', [...selectedIds.value])
  selectedIds.value = []
  mergeMode.value = false
}

function createExtra(): void {
  const seats = Math.max(1, Math.min(12, Number(extraSeatsInput.value) || 4))
  emit('add-extra-table', seats)
}

function badgeClass(state: TableState): string {
  if (state === 'AVAILABLE') return 'border-emerald-800/40 bg-[#EBF3EE] text-[#1E4D36]'
  if (state === 'OCCUPIED') return 'border-[#9A6B43]/50 bg-[#F4E7DA] text-[#5C3A1E]'
  if (state === 'BILL_REQUESTED') return 'border-sky-800/40 bg-[#E5EFF5] text-[#1D4E6B]'
  return 'border-rose-800/40 bg-[#F7E6E8] text-[#6E1F2A]'
}
</script>

<template>
  <section class="space-y-3 rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] p-4 shadow-sm">
    <div class="flex flex-wrap items-center justify-between gap-2 border-b border-[#E7DDD2] pb-3">
      <div>
        <p class="font-mono text-[11px] font-semibold uppercase tracking-wider text-[#8A5D38]">
          Floor Plan · Peran {{ activeRole }} · Total {{ counts.total }} Meja ({{ counts.extra }} Extra)
        </p>
        <h2 class="text-base font-bold text-[#241914]">{{ t('tables.floorPlanTitle') }}</h2>
      </div>
      <div class="flex flex-wrap gap-1.5 font-mono text-[11px]">
        <span class="rounded-md bg-[#EFE7DE] px-2 py-1 text-[#4A3528]">Grup Gabung: {{ counts.mergedGroups }}</span>
        <span class="rounded-md bg-[#EBF3EE] px-2 py-1 text-[#1E4D36]">Kosong: {{ counts.available }}</span>
        <span class="rounded-md bg-[#F4E7DA] px-2 py-1 text-[#5C3A1E]">Terisi: {{ counts.occupied }}</span>
        <span class="rounded-md bg-[#E5EFF5] px-2 py-1 text-[#1D4E6B]">Minta Bill: {{ counts.bill }}</span>
        <span class="rounded-md bg-[#F7E6E8] px-2 py-1 text-[#6E1F2A]">Refund Hold: {{ counts.hold }}</span>
      </div>
    </div>

    <!-- Bar Aksi Gabung Meja & Tambah Meja Extra -->
    <div class="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-[#E7DDD2] bg-white p-2.5 text-xs">
      <div class="flex flex-wrap items-center gap-2">
        <button
          type="button"
          class="rounded-lg px-3 py-1.5 font-semibold transition"
          :class="mergeMode ? 'bg-[#8A5D38] text-white' : 'bg-[#241914] text-[#F6E7D7] hover:bg-[#3A281F]'"
          @click="toggleMergeMode"
        >
          {{ mergeMode ? `Mode Gabung Aktif (${selectedIds.length} dipilih)` : 'Gabung Meja' }}
        </button>

        <button
          v-if="mergeMode"
          type="button"
          :disabled="selectedIds.length < 2"
          class="rounded-lg bg-emerald-800 px-3 py-1.5 font-semibold text-white disabled:opacity-40"
          @click="confirmMerge"
        >
          Terapkan Gabung
        </button>
        <button
          v-if="mergeMode"
          type="button"
          class="rounded-lg border border-[#D8CBB9] px-2.5 py-1.5 font-semibold text-[#4A3528]"
          @click="toggleMergeMode"
        >
          Batal
        </button>
      </div>

      <div class="flex flex-wrap items-center gap-1.5">
        <label class="font-mono text-[11px] text-[#6A5546]" for="extra-seats">Kursi Extra:</label>
        <input
          id="extra-seats"
          v-model.number="extraSeatsInput"
          type="number"
          min="1"
          max="12"
          class="w-16 rounded-lg border border-[#D8CBB9] bg-[#FAF7F4] px-2 py-1 font-mono text-xs text-[#241914]"
        />
        <button
          type="button"
          class="rounded-lg bg-[#9A6B43] px-3 py-1.5 font-semibold text-[#FFF9F3] hover:bg-[#825835]"
          @click="createExtra"
        >
          + Meja Extra
        </button>
      </div>
    </div>

    <!-- Filter Zona & Status -->
    <div class="flex flex-wrap items-center justify-between gap-2 text-xs">
      <div class="flex flex-wrap gap-1">
        <button
          v-for="z in (['ALL', 'Indoor', 'BARISTA', 'Terrace', 'Extra'] as const)"
          :key="z"
          type="button"
          class="rounded-md px-2.5 py-1 font-semibold"
          :class="zoneFilter === z ? 'bg-[#241914] text-[#F6E7D7]' : 'bg-[#EFE7DE] text-[#4A3528]'"
          @click="zoneFilter = z"
        >
          {{ z === 'ALL' ? 'Semua Zona' : z }}
        </button>
      </div>
      <div class="flex flex-wrap gap-1">
        <button
          v-for="st in (['ALL', 'AVAILABLE', 'OCCUPIED', 'BILL_REQUESTED', 'REFUND_HOLD'] as const)"
          :key="st"
          type="button"
          class="rounded-md px-2 py-1 font-mono text-[11px]"
          :class="stateFilter === st ? 'bg-[#8A5D38] text-white' : 'bg-[#EFE7DE] text-[#4A3528]'"
          @click="stateFilter = st"
        >
          {{ st }}
        </button>
      </div>
    </div>

    <!-- Grid Meja -->
    <div class="grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:grid-cols-5 lg:grid-cols-6">
      <div
        v-for="t in filteredTables"
        :key="t.id"
        class="flex flex-col justify-between rounded-xl border p-2.5 transition"
        :class="[
          badgeClass(t.state),
          selectedIds.includes(t.id) ? 'ring-2 ring-[#241914] ring-offset-2 ring-offset-[#FAF7F4]' : '',
        ]"
      >
        <button type="button" class="text-left" @click="handleCardClick(t)">
          <div class="flex items-center justify-between gap-1">
            <span class="font-mono text-sm font-extrabold">{{ t.code }}</span>
            <span class="font-mono text-[10px] opacity-80">
              {{ t.seats + (t.extraSeats ?? 0) }}p
            </span>
          </div>
          <p class="mt-0.5 text-[11px] font-medium opacity-90">
            {{ t.zone }} · {{ t.waiterName }}
          </p>
          <p v-if="t.mergedGroupId" class="mt-0.5 font-mono text-[10px] font-bold underline">
            Gabung: {{ t.mergedGroupId }}
          </p>
          <p class="mt-1.5 font-mono text-xs font-bold tabular-nums">
            {{ t.subtotal > 0 ? `Rp ${t.subtotal.toLocaleString('id-ID')}` : 'Siap terima tamu' }}
          </p>
        </button>

        <div class="mt-2 flex flex-wrap items-center justify-between gap-1 border-t border-black/10 pt-1.5">
          <span class="font-mono text-[10px] font-semibold">{{ t.state }}</span>
          <div class="flex items-center gap-1">
            <button
              v-if="t.mergedGroupId"
              type="button"
              class="rounded bg-black/15 px-1.5 py-0.5 font-mono text-[10px] font-semibold hover:bg-black/25"
              @click="emit('unmerge-group', t.mergedGroupId)"
            >
              Pisah
            </button>
            <button
              v-if="t.isExtra"
              type="button"
              class="rounded bg-black/15 px-1.5 py-0.5 font-mono text-[10px] font-semibold hover:bg-black/25"
              @click="emit('adjust-extra-seats', t.id, 1)"
            >
              +k
            </button>
            <button
              v-if="t.isExtra"
              type="button"
              class="rounded bg-rose-900/20 px-1.5 py-0.5 font-mono text-[10px] font-semibold hover:bg-rose-900/35"
              @click="emit('remove-extra-table', t.id)"
            >
              Hapus
            </button>
            <button
              type="button"
              class="rounded bg-black/10 px-1.5 py-0.5 font-mono text-[10px] font-semibold hover:bg-black/20"
              @click="emit('cycle-state', t.id)"
            >
              Ubah
            </button>
          </div>
        </div>
      </div>
    </div>
  </section>
</template>
