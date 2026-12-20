<!-- StationQueueView.vue — Antrean terpisah khusus akun KITCHEN (Dapur) atau BAR -->
<script setup lang="ts">
import { computed } from 'vue'
import type { KitchenTicket, KitchenTicketStatus, StaffRole, StationType } from '../../types/nadira'

const props = defineProps<{
  station: StationType
  tickets: KitchenTicket[]
  activeRole: StaffRole
}>()

const emit = defineEmits<{
  (e: 'advance-ticket', ticketId: string): void
}>()

const stationTickets = computed(() => props.tickets.filter((tk) => tk.station === props.station))

const title = computed(() =>
  props.station === 'KITCHEN' ? 'Antrean Dapur (Kitchen)' : 'Antrean Bar (Coffee & Racik)',
)

const locationHint = computed(() =>
  props.station === 'KITCHEN'
    ? 'Lokasi Terpisah · Akun Kitchen · Khusus menu masakan & gorengan'
    : 'Lokasi Terpisah · Akun Bar · Khusus espresso, minuman & racikan',
)

function statusBadge(st: KitchenTicketStatus): string {
  if (st === 'QUEUED') return 'bg-[#F4E7DA] text-[#5C3A1E]'
  if (st === 'PREPARING') return 'bg-[#E5EFF5] text-[#1D4E6B]'
  return 'bg-[#EBF3EE] text-[#1E4D36]'
}
</script>

<template>
  <section class="space-y-3 rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] p-4 shadow-sm">
    <div class="flex flex-wrap items-center justify-between gap-2 border-b border-[#E7DDD2] pb-3">
      <div>
        <p class="font-mono text-[11px] font-semibold uppercase tracking-wider text-[#8A5D38]">
          {{ locationHint }} · Login: {{ activeRole }}
        </p>
        <h2 class="text-base font-bold text-[#241914]">{{ title }}</h2>
      </div>
      <span class="rounded-full bg-[#241914] px-3 py-1 font-mono text-xs text-[#F6E7D7]">
        {{ stationTickets.length }} TIKET {{ station }}
      </span>
    </div>

    <div v-if="stationTickets.length === 0" class="rounded-xl border border-dashed border-[#D8CBB9] bg-white p-6 text-center text-xs text-[#7A6250]">
      Tidak ada tiket aktif di area {{ station }}.
    </div>

    <div v-else class="grid gap-3 md:grid-cols-3">
      <article
        v-for="tk in stationTickets"
        :key="tk.id"
        class="flex flex-col justify-between rounded-xl border border-[#DFD4C8] bg-white p-3.5"
      >
        <div>
          <div class="flex items-center justify-between gap-2">
            <span class="font-mono text-xs font-bold text-[#241914]">{{ tk.orderNumber }} · {{ tk.tableCode }}</span>
            <span class="rounded-full px-2 py-0.5 font-mono text-[10px] font-bold" :class="statusBadge(tk.status)">
              {{ tk.status }}
            </span>
          </div>
          <p class="mt-1 font-mono text-[11px] text-[#7A6250]">AREA {{ tk.station }} · {{ tk.elapsedMin }} mnt</p>
          <p class="mt-2 text-xs text-[#37261D]">{{ tk.itemsSummary }}</p>
        </div>

        <button
          type="button"
          class="mt-3 w-full rounded-lg bg-[#241914] px-3 py-2 text-xs font-semibold text-[#F6E7D7] hover:bg-[#3A281F]"
          @click="emit('advance-ticket', tk.id)"
        >
          {{ tk.status === 'QUEUED' ? 'Mulai Proses' : tk.status === 'PREPARING' ? 'Tandai Siap Saji' : 'Selesai / Serahkan' }}
        </button>
      </article>
    </div>
  </section>
</template>
