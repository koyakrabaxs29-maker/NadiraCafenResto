<!-- [Oultra29] OpsThresholdsView.vue — Snapshot ambang & closeout -->
<script setup lang="ts">
import type { OpsSnapshot } from '../../types/nadira'

defineProps<{
  ops: OpsSnapshot
  closeoutLogPath: string
  lastGateTimestamp: string
}>()
</script>

<template>
  <section class="space-y-4 rounded-xl border border-stone-200 bg-white p-5 shadow-sm">
    <div class="flex items-center justify-between border-b border-stone-100 pb-3">
      <div>
        <h2 class="text-base font-semibold text-stone-900">Observabilitas &amp; Ambang Ops</h2>
        <p class="text-xs text-stone-500">Acuan check-thresholds.ps1 (ExitCode 0=OK, 1=WARN, 2=CRIT)</p>
      </div>
      <span class="rounded-full bg-emerald-100 px-3 py-1 font-mono text-xs font-semibold text-emerald-900">
        OVERALL: {{ ops.overallLevel }} (EXIT 0)
      </span>
    </div>

    <div class="grid gap-3 sm:grid-cols-3">
      <div class="rounded-xl border border-stone-200 bg-[#F7F5F2] p-4">
        <p class="font-mono text-xs text-stone-500">DISK D: FREE</p>
        <p class="mt-1 font-mono text-xl font-semibold text-stone-900">{{ ops.diskDFreeGB }} GB</p>
        <p class="mt-1 text-xs text-emerald-700">Normal &gt;= 20 GB · CRIT &lt; 5 GB</p>
      </div>
      <div class="rounded-xl border border-stone-200 bg-[#F7F5F2] p-4">
        <p class="font-mono text-xs text-stone-500">ERROR LOG</p>
        <p class="mt-1 font-mono text-xl font-semibold text-stone-900">{{ ops.errLogBytes }} B</p>
        <p class="mt-1 text-xs text-emerald-700">server-test.err.log bersih</p>
      </div>
      <div class="rounded-xl border border-stone-200 bg-[#F7F5F2] p-4">
        <p class="font-mono text-xs text-stone-500">BACKUP TERBARU</p>
        <p class="mt-1 truncate font-mono text-sm font-semibold text-stone-900">{{ ops.dumpName }}</p>
        <p class="mt-1 text-xs text-emerald-700">Umur {{ ops.backupAgeLabel }} · SHA-256 MATCH</p>
      </div>
    </div>

    <div class="rounded-xl border border-stone-200 bg-stone-50 p-4 font-mono text-xs text-stone-700">
      <p>Closeout Status : {{ ops.closeoutStatus }} ({{ lastGateTimestamp }})</p>
      <p class="mt-1">Closeout Log    : {{ closeoutLogPath }}</p>
    </div>
  </section>
</template>
