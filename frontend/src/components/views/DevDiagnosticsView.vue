<!-- [Oultra29] Diagnostik Pengembang (Break-Glass / Dev Tools) -->
<script setup lang="ts">
defineProps<{
  role: string
  authMode: string
  breakGlassReason?: string
}>()
</script>

<template>
  <section class="rounded-xl border border-amber-400 bg-amber-50/60 p-5 space-y-3">
    <div class="text-xs uppercase tracking-wider font-semibold text-amber-800">
      Mode Teknis · {{ authMode }}
    </div>
    <h2 class="text-lg font-semibold text-stone-900">Diagnostik & RBAC ({{ role }})</h2>
    <p class="text-sm text-stone-700">
      Alasan break-glass: {{ breakGlassReason || 'Tidak aktif (mode dev/staging)' }}
    </p>
    <p class="text-xs text-stone-600">
      Akun pengembang dikecualikan dari antrean POS, pembukuan operasional, dan daftar staf shift.
    </p>
  </section>
</template>