<!-- [Oultra29] RefundConfirmModal.vue — Modal Konfirmasi Sebelum POST /api/pos/orders/:orderId/refund -->
<script setup lang="ts">
import { useI18n } from 'vue-i18n'
const { t } = useI18n()
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import type { RefundOrderSummary, RefundSubmitPayload } from '../../types/nadira'

const props = withDefaults(
  defineProps<{
    open: boolean
    order: RefundOrderSummary | null
    idempotencyKey: string
    reason: string
    submitting?: boolean
  }>(),
  { submitting: false },
)

const emit = defineEmits<{
  (e: 'cancel'): void
  (e: 'confirm', payload: RefundSubmitPayload): void
}>()

const copied = ref<boolean>(false)
let copyTimer: ReturnType<typeof setTimeout> | null = null

const formattedAmount = computed<string>(() => {
  if (!props.order) return 'Rp 0'
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(props.order.totalAmount)
})

const isReplayCheck = computed<boolean>(() => props.order?.status === 'REFUNDED')

async function copyKey(): Promise<void> {
  if (!props.idempotencyKey) return
  try {
    await navigator.clipboard.writeText(props.idempotencyKey)
    copied.value = true
    if (copyTimer) clearTimeout(copyTimer)
    copyTimer = setTimeout(() => { copied.value = false }, 1800)
  } catch {
    copied.value = false
  }
}

function handleConfirm(): void {
  if (!props.order || props.submitting || props.order.status === 'VOID') return
  emit('confirm', {
    orderId: props.order.id,
    idempotencyKey: props.idempotencyKey.trim(),
    reason: props.reason.trim(),
  })
}

function onKeyDown(event: KeyboardEvent): void {
  if (event.key === 'Escape' && props.open && !props.submitting) emit('cancel')
}

watch(
  () => props.open,
  (isOpen) => {
    if (isOpen) window.addEventListener('keydown', onKeyDown)
    else {
      window.removeEventListener('keydown', onKeyDown)
      copied.value = false
    }
  },
  { immediate: true },
)

onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKeyDown)
  if (copyTimer) clearTimeout(copyTimer)
})
</script>

<template>
  <Teleport to="body">
    <div
      v-if="open && order"
      class="fixed inset-0 z-50 flex items-center justify-center bg-stone-950/60 p-4 backdrop-blur-[1px]"
      role="dialog"
      aria-modal="true"
      aria-labelledby="refund-confirm-title"
      @click.self="!submitting && emit('cancel')"
    >
      <div class="w-full max-w-md rounded-2xl border border-stone-200 bg-white p-5 shadow-xl">
        <div class="flex items-start justify-between gap-3 border-b border-stone-100 pb-3">
          <div>
            <p class="font-mono text-[11px] font-semibold uppercase tracking-wider text-amber-800">
              Konfirmasi Transaksi
            </p>
            <h2 id="refund-confirm-title" class="text-base font-semibold text-stone-900">
              {{ isReplayCheck ? 'Kirim Ulang (Cek Replay)' : 'Konfirmasi Refund Pesanan' }}
            </h2>
          </div>
          <span
            class="rounded-full border px-2.5 py-0.5 font-mono text-[11px] font-semibold"
            :class="isReplayCheck ? 'border-sky-200 bg-sky-50 text-sky-800' : 'border-amber-200 bg-amber-50 text-amber-900'"
          >
            {{ order.status }}
          </span>
        </div>

        <div class="mt-4 space-y-3">
          <div class="rounded-xl border border-stone-200 bg-[#F7F5F2] p-3.5">
            <div class="flex items-center justify-between text-xs text-stone-500">
              <span class="font-mono">{{ order.orderNumber }}</span>
              <span>{{ order.tableLabel }}</span>
            </div>
            <p class="mt-1 font-mono text-2xl font-bold tabular-nums text-[#3B261C]">
              {{ formattedAmount }}
            </p>
          </div>

          <dl class="space-y-2 text-xs">
            <div class="flex items-center justify-between gap-3 border-b border-stone-100 pb-2">
              <dt class="text-stone-500">{{ t('refunds.reasonLabel') }}</dt>
              <dd class="font-medium text-stone-900">{{ reason }}</dd>
            </div>
            <div class="space-y-1 pt-0.5">
              <div class="flex items-center justify-between">
                <dt class="text-stone-500">Idempotency Key</dt>
                <button
                  type="button"
                  class="font-mono text-[11px] font-semibold text-[#3B261C] underline hover:text-stone-950"
                  @click="copyKey"
                >
                  {{ copied ? 'Tersalin' : 'Salin key' }}
                </button>
              </div>
              <dd class="break-all rounded-lg border border-stone-200 bg-stone-50 px-2.5 py-2 font-mono text-[11px] text-stone-800">
                {{ idempotencyKey }}
              </dd>
            </div>
          </dl>

          <div class="rounded-xl border border-amber-200 bg-amber-50/80 p-3 text-[11px] text-amber-950">
            <p class="font-semibold">Proteksi Ledger &amp; Seed Aktif</p>
            <p class="mt-0.5">
              Hanya menargetkan <span class="font-mono">orderId={{ order.id }}</span>. 6 baris seed
              (<span class="font-mono">order_id = null</span>) tidak pernah disentuh.
            </p>
          </div>
        </div>

        <div class="mt-5 flex items-center justify-end gap-2">
          <button
            type="button"
            :disabled="submitting"
            class="rounded-xl border border-stone-300 px-4 py-2 text-xs font-semibold text-stone-700 hover:bg-stone-50 disabled:cursor-not-allowed disabled:opacity-40"
            @click="emit('cancel')"
          >
            Batal
          </button>
          <button
            type="button"
            :disabled="submitting || order.status === 'VOID'"
            class="rounded-xl bg-[#3B261C] px-4 py-2 text-xs font-semibold text-amber-50 transition hover:bg-[#241914] disabled:cursor-not-allowed disabled:opacity-50"
            @click="handleConfirm"
          >
            {{ submitting ? 'Mengirim Refund...' : 'Ya, Kirim Refund' }}
          </button>
        </div>
      </div>
    </div>
  </Teleport>
</template>
