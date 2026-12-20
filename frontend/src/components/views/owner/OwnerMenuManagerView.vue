<!-- [Oultra29] Manajemen Menu Owner -->
<script setup lang="ts">
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="rounded-xl border border-stone-300 bg-white p-5 space-y-3">
    <div class="text-xs uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
    <h2 class="text-lg font-semibold text-stone-900">Manajemen Menu & Stok</h2>
    <p class="text-sm text-stone-600">
      Kelola kategori (Coffee, Resto, Pastry), harga jual, ketersediaan stok, dan status aktif menu.
    </p>
  </section>
</template>