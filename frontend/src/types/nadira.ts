export type ThresholdLevel = 'OK' | 'WARN' | 'CRIT'
// [Oultra29] Kontrak tipe frontend Nadira Cafe & Resto (akun KITCHEN & BAR terpisah)
export type NavSectionId =
  | 'owner-overview'
  | 'owner-ledger'
  | 'owner-menu'
  | 'owner-staff'
  | 'owner-refund-audit'
  | 'reservations'
  | 'pos-refund'
  | 'tables-floor'
  | 'bar-queue'
  | 'kitchen-queue'
  | 'dev-diagnostics'
  | 'ops-thresholds'

export type StaffRole = 'OWNER' | 'WAITER' | 'BARISTA' | 'CHEF' | 'CASHIER' | 'DEVELOPER'
export type TableState = 'AVAILABLE' | 'OCCUPIED' | 'BILL_REQUESTED' | 'REFUND_HOLD'
export type KitchenTicketStatus = 'QUEUED' | 'PREPARING' | 'READY'
export type StationType = 'KITCHEN' | 'BAR'

export interface CafeTable {
  id: string
  code: string
  zone: 'Indoor' | 'Bar' | 'Terrace' | 'Extra'
  seats: number
  extraSeats?: number
  isExtra?: boolean
  mergedGroupId?: string | null
  state: TableState
  activeOrderId?: string
  waiterName: string
  subtotal: number
}

export interface KitchenTicket {
  id: string
  orderNumber: string
  tableCode: string
  station: StationType
  itemsSummary: string
  status: KitchenTicketStatus
  elapsedMin: number
}

export interface RefundOrderSummary {
  id: string
  orderNumber: string
  tableLabel: string
  totalAmount: number
  status: 'PAID' | 'REFUNDED' | 'IN_PROGRESS' | 'VOID'
  hasActiveLedger: boolean
}

export interface RefundSubmitPayload {
  orderId: string
  idempotencyKey?: string
  reason?: string
  refundedBy?: string
  refundReason?: string
  role?: string
}

export type RefundOutcomeStatus = 'idle' | 'in-progress' | 'fresh' | 'replay' | 'error'

export interface RefundOutcomeResult {
  status: Exclude<RefundOutcomeStatus, 'idle' | 'in-progress'>
  httpStatus?: number
  code?: string
  replayed?: boolean
  orderStatus?: string
  message: string
  refundId?: string
  processedAt?: string
}

export interface OpsSnapshot {
  apiHealthy: boolean
  backupAgeLabel: string
  overallLevel: ThresholdLevel
  seedCount: number
  closeoutStatus: 'CLOSED' | 'HOLD_REVIEW'
  dumpName: string
  diskDFreeGB: number
  errLogBytes: number
}