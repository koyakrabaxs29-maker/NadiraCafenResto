<!-- [Oultra29] LedgerSeedView.vue — Proteksi 6 baris seed order_id = null -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t } = useI18n()
interface LedgerRow {
  id: string
  category: string
  note: string
  amount: number
  orderId: string | null
  isSeed: boolean
}

const rows: LedgerRow[] = [
  { id: 'SEED-01', category: 'RESTOCK', note: 'Seed awal kopi & susu (Jan)', amount: -1450000, orderId: null, isSeed: true },
  { id: 'SEED-02', category: 'PAYROLL', note: 'Seed gaji shift awal (Feb)', amount: -3200000, orderId: null, isSeed: true },
  { id: 'SEED-03', category: 'UTILITY', note: 'Seed listrik & air (Feb)', amount: -850000, orderId: null, isSeed: true },
  { id: 'SEED-04', category: 'RESTOCK', note: 'Seed bahan pastry (Des)', amount: -980000, orderId: null, isSeed: true },
  { id: 'SEED-05', category: 'PAYROLL', note: 'Seed bonus barista (Des)', amount: -750000, orderId: null, isSeed: true },
  { id: 'SEED-06', category: 'UTILITY', note: 'Seed internet POS (Des)', amount: -420000, orderId: null, isSeed: true },
  { id: 'LED-042', category: 'ORDER_PAID', note: 'Order #ORD-20261219-042', amount: 85000, orderId: 'ord-042', isSeed: false },
]
</script>

<template>
  <section class="space-y-4 rounded-xl border border-stone-200 bg-white p-5 shadow-sm">
    <div class="flex flex-wrap items-center justify-between gap-2 border-b border-stone-100 pb-3">
      <div>
        <h2 class="text-base font-semibold text-stone-900">Ledger &amp; Seed Safety</h2>
        <p class="text-xs text-stone-500">
          6 baris seed (<span class="font-mono">order_id = null</span>) dikunci agar tidak dianggap orphan atau di-refund.
        </p>
      </div>
      <span class="rounded-full border border-amber-300 bg-amber-50 px-3 py-1 font-mono text-xs font-semibold text-amber-900">
        6 SEED PROTECTED
      </span>
    </div>

    <div class="overflow-x-auto">
      <table class="w-full text-left text-sm">
        <thead class="border-b border-stone-200 font-mono text-xs uppercase text-stone-500">
          <tr>
            <th class="py-2 pr-3">ID</th>
            <th class="py-2 pr-3">Kategori</th>
            <th class="py-2 pr-3">order_id</th>
            <th class="py-2 pr-3">{{ t('ledger.colNotes') }}</th>
            <th class="py-2 text-right">{{ t('ledger.colAmount') }}</th>
          </tr>
        </thead>
        <tbody class="divide-y divide-stone-100">
          <tr v-for="row in rows" :key="row.id" :class="row.isSeed ? 'bg-amber-50/40' : ''">
            <td class="py-2.5 pr-3 font-mono text-xs font-medium">{{ row.id }}</td>
            <td class="py-2.5 pr-3">
              <span
                class="rounded-full px-2 py-0.5 font-mono text-[11px] font-semibold"
                :class="row.isSeed ? 'bg-amber-100 text-amber-900' : 'bg-emerald-100 text-emerald-900'"
              >
                {{ row.isSeed ? 'SEED · LOCKED' : row.category }}
              </span>
            </td>
            <td class="py-2.5 pr-3 font-mono text-xs text-stone-600">{{ row.orderId ?? 'null' }}</td>
            <td class="py-2.5 pr-3 text-stone-700">{{ row.note }}</td>
            <td class="py-2.5 text-right font-mono text-xs tabular-nums">
              Rp {{ row.amount.toLocaleString('id-ID') }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
  </section>
</template>
