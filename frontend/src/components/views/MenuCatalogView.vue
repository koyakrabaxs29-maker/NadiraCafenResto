<!-- [Oultra29] Katalog Menu terintegrasi alur Waiter & Meja Aktif -->
<script setup lang="ts">
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  addItemToTable,
  clearActiveWaiterTable,
  clearTableOrder,
  selectWaiterTable,
  updateTableItemQty,
  useWaiterTableSession,
} from '../../services/waiterTableSession'

type CatalogCategory = 'Coffee' | 'Resto' | 'Pastry' | 'Beverage'
type CatalogStation = 'Bar' | 'Kitchen' | 'Pastry'

interface Props {
  activeRole?: string
  initialTableId?: string
  initialTableLabel?: string
}

const props = withDefaults(defineProps<Props>(), {
  activeRole: 'waiter',
  initialTableId: '',
  initialTableLabel: '',
})

const emit = defineEmits<{
  (e: 'back-to-tables'): void
  (e: 'order-submitted', payload: { tableId: string; total: number; count: number }): void
}>()

interface CatalogItem {
  id: string
  sku: string
  name: string
  category: CatalogCategory
  station: CatalogStation
  price: number
  available: boolean
  preOrderEligible: boolean
  noteId: string
  noteEn: string
}

const { locale } = useI18n()
const {
  activeTable,
  activeTableItems,
  activeTableCount,
  activeTableSubtotal,
} = useWaiterTableSession()

if (props.initialTableId && (!activeTable.value || activeTable.value.id !== props.initialTableId)) {
  selectWaiterTable(
    {
      id: props.initialTableId,
      label: props.initialTableLabel || props.initialTableId,
    },
    true
  )
}

const OWNER_MENU_KEY = 'nadira_owner_menu_v1'
const isWaiterRole = computed(() => (props.activeRole || '').toLowerCase() === 'waiter')
const targetTableId = computed(() => activeTable.value?.id || 'WALK-IN')
const targetTableLabel = computed(
  () => activeTable.value?.label || (locale.value === 'en' ? 'Walk-In / Unassigned' : 'Tanpa Meja')
)

const BASE_CATALOG: CatalogItem[] = [
  { id: 'MN-01', sku: 'COF-AREN', name: 'Kopi Susu Gula Aren', category: 'Coffee', station: 'Bar', price: 28000, available: true, preOrderEligible: true, noteId: 'Espresso house blend, susu segar, gula aren cair.', noteEn: 'House blend espresso, fresh milk, palm sugar syrup.' },
  { id: 'MN-02', sku: 'COF-V60', name: 'V60 House Blend', category: 'Coffee', station: 'Bar', price: 32000, available: true, preOrderEligible: true, noteId: 'Manual brew clean notes, cocok panas atau es.', noteEn: 'Clean manual pour-over notes, served hot or iced.' },
  { id: 'MN-03', sku: 'RST-KEC', name: 'Nasi Goreng Kecombrang', category: 'Resto', station: 'Kitchen', price: 48000, available: true, preOrderEligible: true, noteId: 'Wangi kecombrang segar dengan telur mata sapi & acar.', noteEn: 'Fragrant torch ginger fried rice with fried egg & pickles.' },
  { id: 'MN-04', sku: 'RST-AGL', name: 'Pasta Aglio e Olio', category: 'Resto', station: 'Kitchen', price: 52000, available: true, preOrderEligible: false, noteId: 'Bawang putih tumis, cabai kering, minyak zaitun, parmesan.', noteEn: 'Sauteed garlic, chili flakes, olive oil, parmesan.' },
  { id: 'MN-05', sku: 'PST-CRS', name: 'Butter Croissant', category: 'Pastry', station: 'Pastry', price: 26000, available: true, preOrderEligible: true, noteId: 'Lapisan renyah beraroma mentega, panggang pagi hari.', noteEn: 'Flaky butter layers, baked fresh every morning.' },
  { id: 'MN-06', sku: 'PST-BSQ', name: 'Basque Burnt Cheesecake', category: 'Pastry', station: 'Pastry', price: 38000, available: false, preOrderEligible: true, noteId: 'Tekstur lembut berkaramel, stok terbatas.', noteEn: 'Creamy caramelized center, limited batch.' },
]

function loadCatalog(): CatalogItem[] {
  try {
    const raw = localStorage.getItem(OWNER_MENU_KEY)
    if (!raw) return [...BASE_CATALOG]
    const parsed = JSON.parse(raw) as Array<Partial<CatalogItem>>
    if (!Array.isArray(parsed) || parsed.length === 0) return [...BASE_CATALOG]
    const metaBySku = new Map(BASE_CATALOG.map((item) => [item.sku, item]))
    return parsed.map((entry, idx) => {
      const sku = String(entry.sku ?? `MN-${idx + 1}`).toUpperCase()
      const fallback = metaBySku.get(sku)
      const category: CatalogCategory =
        entry.category === 'Coffee' || entry.category === 'Resto' || entry.category === 'Pastry' || entry.category === 'Beverage'
          ? entry.category
          : (fallback?.category ?? 'Coffee')
      const station: CatalogStation =
        entry.station === 'Bar' || entry.station === 'Kitchen' || entry.station === 'Pastry'
          ? entry.station
          : (fallback?.station ?? 'Bar')
      return {
        id: String(entry.id ?? fallback?.id ?? `MN-${idx + 1}`),
        sku,
        name: String(entry.name ?? fallback?.name ?? sku),
        category,
        station,
        price: Math.max(0, Number(entry.price ?? fallback?.price ?? 0) || 0),
        available: entry.available ?? fallback?.available ?? true,
        preOrderEligible: entry.preOrderEligible ?? fallback?.preOrderEligible ?? false,
        noteId: fallback?.noteId ?? 'Menu siap saji Nadira Cafe.',
        noteEn: fallback?.noteEn ?? 'Freshly prepared at Nadira Cafe.',
      }
    })
  } catch {
    return [...BASE_CATALOG]
  }
}

const catalog = ref<CatalogItem[]>(loadCatalog())
const searchQuery = ref('')
const activeCategory = ref<'ALL' | CatalogCategory>('ALL')
const onlyAvailable = ref(false)
const submittedNotice = ref('')
const categories: Array<'ALL' | CatalogCategory> = ['ALL', 'Coffee', 'Resto', 'Pastry', 'Beverage']

function formatPrice(amount: number): string {
  const tag = locale.value === 'en' ? 'en-ID' : 'id-ID'
  return `Rp ${new Intl.NumberFormat(tag, { maximumFractionDigits: 0 }).format(amount)}`
}

const filteredCatalog = computed<CatalogItem[]>(() => {
  const q = searchQuery.value.trim().toLowerCase()
  return catalog.value.filter((item) => {
    if (activeCategory.value !== 'ALL' && item.category !== activeCategory.value) return false
    if (onlyAvailable.value && !item.available) return false
    if (!q) return true
    const note = locale.value === 'en' ? item.noteEn : item.noteId
    return (
      item.name.toLowerCase().includes(q) ||
      item.sku.toLowerCase().includes(q) ||
      item.station.toLowerCase().includes(q) ||
      note.toLowerCase().includes(q)
    )
  })
})

function handleAddItem(item: CatalogItem): void {
  if (!item.available) return
  submittedNotice.value = ''
  addItemToTable(targetTableId.value, {
    sku: item.sku,
    name: item.name,
    station: item.station,
    price: item.price,
  })
}

function handleSendOrder(): void {
  if (activeTableItems.value.length === 0) return
  const payload = {
    tableId: targetTableId.value,
    total: activeTableSubtotal.value,
    count: activeTableCount.value,
  }
  emit('order-submitted', payload)
  clearTableOrder(targetTableId.value)
  submittedNotice.value =
    locale.value === 'en'
      ? `Order sent for ${targetTableLabel.value}`
      : `Pesanan dikirim untuk ${targetTableLabel.value}`
}
</script>

<template>
  <section class="space-y-5">
    <header class="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-stone-200 bg-white p-4">
      <div class="space-y-1">
        <div class="flex flex-wrap items-center gap-2">
          <span class="rounded-md bg-stone-900 px-2 py-0.5 text-[11px] font-semibold uppercase tracking-wide text-white">
            {{ isWaiterRole ? (locale === 'en' ? 'Waiter Desk' : 'Meja Waiter') : activeRole }}
          </span>
          <span class="rounded-md bg-emerald-50 px-2.5 py-0.5 text-xs font-semibold text-emerald-800">
            {{ locale === 'en' ? 'Active Table' : 'Meja Aktif' }}: {{ targetTableLabel }}
          </span>
        </div>
        <h1 class="text-xl font-bold text-stone-900">
          {{ locale === 'en' ? 'Menu Catalog' : 'Katalog Menu' }}
        </h1>
      </div>

      <div class="flex flex-wrap items-center gap-2">
        <button
          v-if="isWaiterRole"
          type="button"
          class="rounded-lg border border-stone-300 px-3 py-1.5 text-xs font-semibold text-stone-700 hover:bg-stone-50"
          @click="emit('back-to-tables')"
        >
          {{ locale === 'en' ? 'Change Table' : 'Ganti Meja' }}
        </button>
        <button
          v-if="activeTable"
          type="button"
          class="rounded-lg border border-stone-200 px-3 py-1.5 text-xs font-medium text-stone-600 hover:bg-stone-50"
          @click="clearActiveWaiterTable()"
        >
          {{ locale === 'en' ? 'Release Table' : 'Lepas Meja' }}
        </button>
        <span class="rounded-lg bg-stone-900 px-3 py-1.5 text-xs font-semibold tabular-nums text-white">
          {{ activeTableCount }} · {{ formatPrice(activeTableSubtotal) }}
        </span>
      </div>
    </header>

    <div
      v-if="submittedNotice"
      class="rounded-xl border border-emerald-200 bg-emerald-50 px-4 py-2.5 text-xs font-semibold text-emerald-800"
    >
      {{ submittedNotice }}
    </div>

    <div class="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-stone-200 bg-white p-3">
      <div class="flex flex-wrap items-center gap-1.5">
        <button
          v-for="cat in categories"
          :key="cat"
          type="button"
          class="rounded-lg px-3 py-1.5 text-xs font-semibold transition"
          :class="activeCategory === cat ? 'bg-stone-900 text-white' : 'bg-stone-100 text-stone-700 hover:bg-stone-200'"
          @click="activeCategory = cat"
        >
          {{ cat === 'ALL' ? (locale === 'en' ? 'All' : 'Semua') : cat }}
        </button>
      </div>
      <div class="flex flex-wrap items-center gap-3">
        <label class="inline-flex items-center gap-1.5 text-xs font-medium text-stone-700">
          <input v-model="onlyAvailable" type="checkbox" />
          <span>{{ locale === 'en' ? 'Available only' : 'Hanya tersedia' }}</span>
        </label>
        <input
          v-model="searchQuery"
          type="text"
          :placeholder="locale === 'en' ? 'Search menu, SKU, notes...' : 'Cari menu, SKU, catatan...'"
          class="w-64 rounded-lg border border-stone-300 px-3 py-1.5 text-sm"
        />
      </div>
    </div>

    <div class="grid grid-cols-1 gap-4 lg:grid-cols-3">
      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:col-span-2">
        <article
          v-for="item in filteredCatalog"
          :key="item.id"
          class="flex flex-col justify-between rounded-xl border border-stone-200 bg-white p-4"
        >
          <div class="space-y-2">
            <div class="flex items-center justify-between gap-2">
              <span class="font-mono text-[11px] text-stone-500">{{ item.sku }} · {{ item.station }}</span>
              <span
                class="rounded-full px-2 py-0.5 text-[11px] font-semibold"
                :class="item.available ? 'bg-emerald-50 text-emerald-700' : 'bg-amber-50 text-amber-700'"
              >
                {{ item.available ? (locale === 'en' ? 'Available' : 'Tersedia') : (locale === 'en' ? 'Out of Stock' : 'Habis') }}
              </span>
            </div>
            <div class="flex items-start justify-between gap-2">
              <h2 class="text-base font-bold text-stone-900">{{ item.name }}</h2>
              <span v-if="item.preOrderEligible" class="rounded bg-stone-100 px-1.5 py-0.5 text-[10px] font-semibold text-stone-600">
                PO
              </span>
            </div>
            <p class="text-xs leading-relaxed text-stone-600">
              {{ locale === 'en' ? item.noteEn : item.noteId }}
            </p>
          </div>

          <div class="mt-4 flex items-center justify-between border-t border-stone-100 pt-3">
            <span class="text-sm font-bold tabular-nums text-stone-900">{{ formatPrice(item.price) }}</span>
            <button
              type="button"
              :disabled="!item.available"
              class="rounded-lg px-3 py-1.5 text-xs font-semibold transition"
              :class="item.available ? 'bg-stone-900 text-white hover:bg-stone-800' : 'cursor-not-allowed bg-stone-100 text-stone-400'"
              @click="handleAddItem(item)"
            >
              {{ locale === 'en' ? 'Add to Table' : 'Tambah ke Meja' }}
            </button>
          </div>
        </article>
      </div>

      <aside class="h-fit rounded-xl border border-stone-200 bg-white p-4">
        <div class="flex items-center justify-between border-b border-stone-100 pb-3">
          <div>
            <h2 class="text-sm font-bold text-stone-900">
              {{ locale === 'en' ? 'Table Order Draft' : 'Draft Pesanan Meja' }}
            </h2>
            <p class="text-xs text-stone-500">{{ targetTableLabel }}</p>
          </div>
          <button
            v-if="activeTableItems.length > 0"
            type="button"
            class="text-xs font-semibold text-rose-600 hover:underline"
            @click="clearTableOrder(targetTableId)"
          >
            {{ locale === 'en' ? 'Clear' : 'Kosongkan' }}
          </button>
        </div>

        <ul v-if="activeTableItems.length > 0" class="divide-y divide-stone-100 py-2">
          <li v-for="entry in activeTableItems" :key="entry.sku" class="flex items-center justify-between gap-2 py-2.5 text-sm">
            <div>
              <p class="font-medium text-stone-900">{{ entry.name }}</p>
              <p class="text-xs tabular-nums text-stone-500">{{ formatPrice(entry.price) }}</p>
            </div>
            <div class="flex items-center gap-1.5">
              <button
                type="button"
                class="h-6 w-6 rounded border border-stone-300 text-xs font-bold text-stone-700"
                @click="updateTableItemQty(targetTableId, entry.sku, -1)"
              >
                -
              </button>
              <span class="w-5 text-center text-xs font-semibold tabular-nums">{{ entry.qty }}</span>
              <button
                type="button"
                class="h-6 w-6 rounded border border-stone-300 text-xs font-bold text-stone-700"
                @click="updateTableItemQty(targetTableId, entry.sku, 1)"
              >
                +
              </button>
            </div>
          </li>
        </ul>
        <p v-else class="py-6 text-center text-xs text-stone-500">
          {{ locale === 'en' ? 'No items selected for this table yet.' : 'Belum ada item dipilih untuk meja ini.' }}
        </p>

        <div class="space-y-3 border-t border-stone-200 pt-3">
          <div class="flex items-center justify-between text-sm font-bold text-stone-900">
            <span>{{ locale === 'en' ? 'Subtotal' : 'Subtotal' }}</span>
            <span class="tabular-nums">{{ formatPrice(activeTableSubtotal) }}</span>
          </div>
          <button
            type="button"
            :disabled="activeTableItems.length === 0"
            class="w-full rounded-lg px-4 py-2 text-xs font-semibold transition"
            :class="activeTableItems.length > 0 ? 'bg-emerald-700 text-white hover:bg-emerald-800' : 'cursor-not-allowed bg-stone-100 text-stone-400'"
            @click="handleSendOrder"
          >
            {{ locale === 'en' ? 'Submit Order to Station' : 'Kirim Pesanan ke Station' }}
          </button>
        </div>
      </aside>
    </div>
  </section>
</template>