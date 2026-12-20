<!-- [Oultra29] RefundActionPanel.vue — Memicu konfirmasi modal sebelum submit refund -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t } = useI18n()
import { computed, ref, watch } from 'vue'
import type { RefundOrderSummary, RefundOutcomeResult, RefundOutcomeStatus, RefundSubmitPayload } from '../../types/nadira'

const props = withDefaults(
  defineProps<{
    order: RefundOrderSummary | null
    outcome?: RefundOutcomeResult | null
    externalInProgress?: boolean
  }>(),
  { outcome: null, externalInProgress: false },
)

const emit = defineEmits<{
  (e: 'request-confirm', payload: RefundSubmitPayload): void
  (e: 'inspect-ledger', orderId: string): void
}>()

const reason = ref<string>('{{ t('refunds.reasonWrongMenu') }}')
const idempotencyKey = ref<string>('')

function makeKey(orderId: string): string {
  return `idemp-refund-${orderId}-${Math.random().toString(36).slice(2, 8)}`
}

watch(() => props.order?.id, (id) => {
  idempotencyKey.value = id ? makeKey(id) : ''
}, { immediate: true })

const activeStatus = computed<RefundOutcomeStatus>(() => {
  if (props.externalInProgress || props.order?.status === 'IN_PROGRESS') return 'in-progress'
  return props.outcome?.status ?? 'idle'
})

function handleSubmit(): void {
  if (!props.order || activeStatus.value === 'in-progress' || props.order.status === 'VOID') return
  emit('request-confirm', {
    orderId: props.order.id,
    idempotencyKey: idempotencyKey.value,
    reason: reason.value,
  })
}
</script>

<template>
  <section class="rounded-xl border border-stone-200 bg-white p-4 shadow-sm">
    <div class="flex items-start justify-between gap-2 border-b border-stone-100 pb-3">
      <div>
        <p class="text-[11px] font-semibold uppercase tracking-wider text-stone-500">{{ t('refunds.titleIdempotency') }}</p>
        <h2 class="text-base font-semibold text-stone-900">
          {{ order ? `Order #${order.orderNumber}` : 'Pilih pesanan' }}
        </h2>
      </div>
      <span class="rounded-full border px-2.5 py-0.5 font-mono text-[11px] font-semibold uppercase">
        {{ activeStatus }}
      </span>
    </div>
    <form v-if="order" class="mt-4 space-y-3" @submit.prevent="handleSubmit">
      <div>
        <label class="block text-xs font-medium text-stone-700">{{ t('refunds.reasonLabel') }}</label>
        <select v-model="reason" :disabled="activeStatus === 'in-progress'" class="mt-1 w-full rounded-lg border border-stone-300 px-3 py-2 text-sm">
          <option value="{{ t('refunds.reasonWrongMenu') }}">{{ t('refunds.reasonWrongMenu') }}</option>
          <option value="Pesanan dibatalkan pelanggan">Pesanan dibatalkan pelanggan</option>
          <option value="Kualitas produk tidak sesuai">Kualitas produk tidak sesuai</option>
        </select>
      </div>
      <div>
        <label class="block text-xs font-medium text-stone-700">Idempotency Key</label>
        <input v-model="idempotencyKey" type="text" readonly class="mt-1 w-full rounded-lg border border-stone-200 bg-stone-50 px-3 py-2 font-mono text-xs text-stone-700" />
      </div>
      <div v-if="outcome" class="rounded-lg border border-stone-200 bg-stone-50 p-3 text-xs text-stone-800">
        <p class="font-semibold uppercase">{{ outcome.status }}{{ outcome.httpStatus ? ` · HTTP ${outcome.httpStatus}` : '' }}</p>
        <p class="mt-0.5">{{ outcome.message }}</p>
      </div>
      <div class="flex gap-2">
        <button
          type="submit"
          :disabled="activeStatus === 'in-progress' || order.status === 'VOID'"
          class="flex-1 rounded-lg bg-[#3B261C] px-4 py-2 text-sm font-semibold text-amber-50 disabled:opacity-40"
        >
          {{ activeStatus === 'in-progress' ? 'Terkunci (In-Progress)...' : 'Tinjau & Konfirmasi Refund' }}
        </button>
        <button type="button" class="rounded-lg border border-stone-300 px-3 py-2 text-xs font-semibold" @click="emit('inspect-ledger', order.id)">
          Ledger
        </button>
      </div>
    </form>
  </section>
</template>
