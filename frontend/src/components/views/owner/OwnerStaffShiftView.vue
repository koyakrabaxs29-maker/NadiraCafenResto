<!-- [Oultra29] Manajemen Staf & Shift Owner -->
<script setup lang="ts">
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="rounded-xl border border-stone-300 bg-white p-5 space-y-3">
    <div class="rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] px-4 py-3 text-xs">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <span class="font-mono font-bold text-[#6E492B]">AKUN SHIFT ({{ role }}):</span>
        <div class="flex flex-wrap gap-1.5">
          <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Raka · WAITER (T-01..T-15)</span>
          <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Nadia · WAITER (T-16..T-30)</span>
          <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Bima · KASIR (POS &amp; Refund)</span>
          <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Sari · KITCHEN (Dapur)</span>
          <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Aldi · BAR (Bar)</span>
        </div>
      </div>
    </div>
    <div class="text-xs uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
    <h2 class="text-lg font-semibold text-stone-900">Manajemen Staf & Shift</h2>
    <p class="text-sm text-stone-600">
      Atur penugasan Waiter (blok meja), Barista, Chef, dan Cashier per shift (akun Developer tidak masuk daftar shift).
    </p>
  </section>
</template>