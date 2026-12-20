// [Oultra29] Sesi pesanan per-meja untuk integrasi Waiter + TablesFloorView + MenuCatalogView
import { computed, ref } from 'vue'

export interface WaiterActiveTable {
  id: string
  label: string
  zone?: string
  mergedIds?: string[]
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
    ? current.map((row) => (row.sku === item.sku ? { ...row, qty: row.qty + 1 } : row))
    : [...current, { ...item, qty: 1 }]
  ordersByTable.value = { ...ordersByTable.value, [tableId]: next }
  persist()
}

export function updateTableItemQty(tableId: string, sku: string, delta: number): void {
  const current = ordersByTable.value[tableId] ?? []
  const next = current
    .map((row) => (row.sku === sku ? { ...row, qty: row.qty + delta } : row))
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