<!-- [Oultra29] Audit Refund & Idempotency -->
<script setup lang="ts">
defineProps<{
  role: string
}>()
</script>

<template>
  <section class="rounded-xl border border-stone-300 bg-white p-5 space-y-3">
    <div class="text-xs uppercase tracking-wider text-stone-500">Role: {{ role }}</div>
    <h2 class="text-lg font-semibold text-stone-900">Audit Refund & Idempotency</h2>
    <p class="text-sm text-stone-600">
      Pantau riwayat POST /api/pos/orders/:orderId/refund, idempotency-key, replay (200), konflik (409), dan penolakan RBAC (403).
    </p>
  </section>
</template>