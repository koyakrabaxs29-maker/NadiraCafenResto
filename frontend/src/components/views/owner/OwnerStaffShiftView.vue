<!-- [Oultra29] Manajemen Staf & Shift Owner -->
<script setup lang="ts">
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="rounded-xl border border-stone-300 bg-white p-5 space-y-3">
    <div class="text-xs uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
    <h2 class="text-lg font-semibold text-stone-900">Manajemen Staf & Shift</h2>
    <p class="text-sm text-stone-600">
      Atur penugasan Waiter (blok meja), Barista, Chef, dan Cashier per shift (akun Developer tidak masuk daftar shift).
    </p>
  </section>
</template>