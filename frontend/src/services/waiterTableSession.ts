// [Oultra29] Sesi pesanan per-meja untuk integrasi Waiter + TablesFloorView + MenuCatalogView
import { computed, ref } from 'vue'

export interface WaiterActiveTable {
  id: string
  label: string
  zone?: string
  mergedIds?: string[]
}

export interface TableDraftAddon {
  id: string
  name: string
  price: number
}

export interface TableDraftItem {
  sku: string
  name: string
  station: 'Bar' | 'Kitchen' | 'Pastry'
  price: number
  qty: number
  note?: string
  selectedAddons?: Array<{ id: string; name: string; price: number }>
}

const STORAGE_KEY = 'nadira_waiter_table_orders_v1'
const ACTIVE_TABLE_KEY = 'nadira_waiter_active_table_v1'

function readOrders(): Record<string, TableDraftItem[]> {
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (!raw) return {}
    const parsed = JSON.parse(raw) as Record<string, TableDraftItem[]>
    return parsed && typeof parsed === 'object' ? parsed : {}
  } catch {
    return {}
  }
}

function readActiveTable(): WaiterActiveTable | null {
  try {
    const raw = localStorage.getItem(ACTIVE_TABLE_KEY)
    if (!raw) return null
    const parsed = JSON.parse(raw) as WaiterActiveTable
    return parsed && parsed.id ? parsed : null
  } catch {
    return null
  }
}

const activeTable = ref<WaiterActiveTable | null>(readActiveTable())
const ordersByTable = ref<Record<string, TableDraftItem[]>>(readOrders())
const catalogOpenForTable = ref<boolean>(false)

function persist(): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(ordersByTable.value))
    if (activeTable.value) {
      localStorage.setItem(ACTIVE_TABLE_KEY, JSON.stringify(activeTable.value))
    } else {
      localStorage.removeItem(ACTIVE_TABLE_KEY)
    }
  } catch {
    // Abaikan error kuota storage
  }
}

export function selectWaiterTable(table: WaiterActiveTable, openCatalog = true): void {
  activeTable.value = table
  if (!ordersByTable.value[table.id]) {
    ordersByTable.value = { ...ordersByTable.value, [table.id]: [] }
  }
  catalogOpenForTable.value = openCatalog
  persist()
}

export function clearActiveWaiterTable(): void {
  activeTable.value = null
  catalogOpenForTable.value = false
  persist()
}

export function setCatalogOpenForTable(open: boolean): void {
  catalogOpenForTable.value = open
}

export function addItemToTable(
  tableId: string,
  item: Omit<TableDraftItem, 'qty'>
): void {
  const current = ordersByTable.value[tableId] ?? []
    const addonKey = (item.selectedAddons ?? []).map((a) => a.id).sort().join('+')
  const existing = current.find(
    (row) =>
      row.sku === item.sku &&
      (row.selectedAddons ?? []).map((a) => a.id).sort().join('+') === addonKey
  )
  const next = existing
    ? current.map((row) => {
        const rowKey = (row.selectedAddons ?? []).map((a) => a.id).sort().join('+')
        return row.sku === item.sku && rowKey === addonKey ? { ...row, qty: row.qty + 1 } : row
      })
    : [...current, { ...item, qty: 1 }]
  ordersByTable.value = { ...ordersByTable.value, [tableId]: next }
  persist()
}

export function updateTableItemQty(tableId: string, sku: string, delta: number, addonKey?: string): void {
  const current = ordersByTable.value[tableId] ?? []
  const targetIdx = addonKey !== undefined
    ? current.findIndex((row) => row.sku === sku && (row.selectedAddons ?? []).map((a) => a.id).sort().join('+') === addonKey)
    : current.findIndex((row) => row.sku === sku)
  if (targetIdx === -1) return
  const next = current
    .map((row, idx) => (idx === targetIdx ? { ...row, qty: row.qty + delta } : row))
    .filter((row) => row.qty > 0)
  ordersByTable.value = { ...ordersByTable.value, [tableId]: next }
  persist()
}

export function clearTableOrder(tableId: string): void {
  ordersByTable.value = { ...ordersByTable.value, [tableId]: [] }
  persist()
}

export function useWaiterTableSession() {
  const activeTableId = computed(() => activeTable.value?.id ?? '')
  const activeTableItems = computed<TableDraftItem[]>(() => {
    const id = activeTable.value?.id
    if (!id) return []
    return ordersByTable.value[id] ?? []
  })
  const activeTableCount = computed(() =>
    activeTableItems.value.reduce((sum, row) => sum + row.qty, 0)
  )
  const activeTableSubtotal = computed(() =>
    activeTableItems.value.reduce((sum, row) => { const addonSum = (row.selectedAddons ?? []).reduce((a, x) => a + x.price, 0); return sum + (row.price + addonSum) * row.qty }, 0)
  )

  return {
    activeTable,
    activeTableId,
    activeTableItems,
    activeTableCount,
    activeTableSubtotal,
    ordersByTable,
    catalogOpenForTable,
    selectWaiterTable,
    clearActiveWaiterTable,
    setCatalogOpenForTable,
    addItemToTable,
    updateTableItemQty,
    clearTableOrder,
  }
}
// [Oultra29] Alias kompatibilitas sesi meja aktif untuk MenuCatalogView.vue
const _sessionBundle = useWaiterTableSession() as unknown as {
  activeTable?: { value?: { id?: string; tableId?: string; label?: string } }
  ordersByTable?: { value?: Record<string, TableDraftItem[]> }
}

export const activeTableId = computed<string>(() => {
  const tbl = _sessionBundle.activeTable?.value
  return String(tbl?.id ?? tbl?.tableId ?? 'TBL-01')
})

export const activeTableLabel = computed<string>(() => {
  const tbl = _sessionBundle.activeTable?.value
  return String(tbl?.label ?? tbl?.id ?? activeTableId.value)
})

export const activeTableItems = computed<TableDraftItem[]>(() => {
  const map = _sessionBundle.ordersByTable?.value ?? {}
  return map[activeTableId.value] ?? []
})

export const activeTableSubtotal = computed<number>(() =>
  activeTableItems.value.reduce((sum, row) => {
    const addonSum = (row.selectedAddons ?? []).reduce((acc, a) => acc + (Number(a.price) || 0), 0)
    return sum + ((Number(row.price) || 0) + addonSum) * (Number(row.qty) || 0)
  }, 0)
)

export function addItemToActiveTable(
  tableId: string,
  item: Omit<TableDraftItem, 'qty' | 'station'> & { qty?: number; station?: 'Bar' | 'Kitchen' | 'Pastry' | string }
): void {
  const station = (item.station ?? 'Bar') as 'Bar' | 'Kitchen' | 'Pastry'
  addItemToTable(tableId, {
    sku: item.sku,
    name: item.name,
    price: item.price,
    station,
    note: item.note,
    selectedAddons: item.selectedAddons,
  } as never)
}

export function updateActiveTableItemQty(tableId: string, sku: string, nextQty: number): void {
  const current = activeTableItems.value
  const existing = current.find((r) => r.sku === sku)
  if (!existing) return
  updateTableItemQty(tableId, sku, nextQty - existing.qty)
}

export function clearActiveTableOrder(tableId: string): void {
  clearTableOrder(tableId)
}