<!-- [Oultra29] Pembukuan & Ledger Owner/Cashier -->
<script setup lang="ts">
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="rounded-xl border border-stone-300 bg-white p-5 space-y-3">
    <div class="text-xs uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
    <h2 class="text-lg font-semibold text-stone-900">Pembukuan & Ledger Shift</h2>
    <p class="text-sm text-stone-600">
      Rekonsiliasi omzet, pajak, metode pembayaran, dan penutupan shift. Sambungkan ke endpoint ledger/export CSV saat siap.
    </p>
  </section>
</template>