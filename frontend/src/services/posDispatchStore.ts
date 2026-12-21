// [Oultra29] Kanal notifikasi & eskalasi Owner ke pos operasional (WAITER / KITCHEN / BAR / CASHIER)
import { ref } from 'vue'

export type PosStation = 'WAITER' | 'KITCHEN' | 'BAR' | 'CASHIER'

export interface PosNotification {
  id: string
  orderCode: string
  tableLabel: string
  station: PosStation
  reason: 'NOT_STARTED' | 'LATE_DELIVERY' | 'WRONG_TABLE' | 'NO_WAITER_ORDER'
  message: string
  createdAt: string
  acknowledged: boolean
}

const STORAGE_KEY = 'nadira_pos_notifications_v1'

const loadInitial = (): PosNotification[] => {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY)
    if (!raw) return []
    const parsed = JSON.parse(raw)
    return Array.isArray(parsed) ? (parsed as PosNotification[]) : []
  } catch {
    return []
  }
}

export const posNotifications = ref<PosNotification[]>(loadInitial())

const persist = () => {
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(posNotifications.value.slice(0, 50)))
  } catch {
    // Abaikan jika localStorage diblokir
  }
}

export const dispatchPosNotification = (payload: {
  orderCode: string
  tableLabel: string
  station: PosStation
  reason: 'NOT_STARTED' | 'LATE_DELIVERY' | 'WRONG_TABLE' | 'NO_WAITER_ORDER'
  message: string
}): PosNotification => {
  const entry: PosNotification = {
    id: `NTF-${Date.now().toString().slice(-6)}`,
    orderCode: payload.orderCode,
    tableLabel: payload.tableLabel,
    station: payload.station,
    reason: payload.reason,
    message: payload.message,
    createdAt: new Date().toTimeString().slice(0, 5),
    acknowledged: false,
  }
  posNotifications.value = [entry, ...posNotifications.value]
  persist()
  return entry
}

export const acknowledgePosNotification = (id: string) => {
  posNotifications.value = posNotifications.value.map((n) =>
    n.id === id ? { ...n, acknowledged: true } : n
  )
  persist()
}

export const clearAcknowledgedNotifications = () => {
  posNotifications.value = posNotifications.value.filter((n) => !n.acknowledged)
  persist()
}