// [Oultra29] Kanal notifikasi & eskalasi Owner + SLA otomatis makanan/minuman
import { ref } from 'vue'

export type PosStation = 'WAITER' | 'KITCHEN' | 'CHEF' | 'BAR' | 'OWNER' | 'CASHIER'
export type NotificationReason =
  | 'NOT_STARTED'
  | 'LATE_DELIVERY'
  | 'WRONG_TABLE'
  | 'NO_WAITER_ORDER'
  | 'DRINK_SLA_15M'
  | 'FOOD_SLA_20M'

export interface PosNotification {
  id: string
  orderCode: string
  tableLabel: string
  station: PosStation
  recipients: PosStation[]
  reason: NotificationReason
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
    if (!Array.isArray(parsed)) return []
    return (parsed as PosNotification[]).map((item) => ({
      ...item,
      recipients: Array.isArray(item.recipients) && item.recipients.length > 0 ? item.recipients : [item.station],
    }))
  } catch {
    return []
  }
}

export const posNotifications = ref<PosNotification[]>(loadInitial())

const persist = () => {
  try {
    window.localStorage.setItem(STORAGE_KEY, JSON.stringify(posNotifications.value.slice(0, 80)))
  } catch {
    // Abaikan jika localStorage diblokir
  }
}

export const dispatchPosNotification = (payload: {
  orderCode: string
  tableLabel: string
  station: PosStation
  recipients?: PosStation[]
  reason: NotificationReason
  message: string
}): PosNotification => {
  const recipients =
    payload.recipients && payload.recipients.length > 0
      ? Array.from(new Set(payload.recipients))
      : Array.from(new Set<PosStation>([payload.station, 'OWNER']))

  const entry: PosNotification = {
    id: `NTF-${Date.now().toString().slice(-6)}-${Math.floor(Math.random() * 90 + 10)}`,
    orderCode: payload.orderCode,
    tableLabel: payload.tableLabel,
    station: payload.station,
    recipients,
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