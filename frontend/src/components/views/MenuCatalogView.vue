<script setup lang="ts">
// [Oultra29] Katalog Menu terpadu: CRUD + Add-On untuk OWNER & Order Per-Meja untuk WAITER
import { computed, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  ownerMenuItems,
  saveOwnerMenu,
  resetOwnerMenuSeed,
  type MenuAddon,
  type MenuCatalogItem,
  type MenuCategory,
  type MenuStation,
} from '../../services/ownerMenuStore'
import {
  activeTableId,
  activeTableLabel,
  activeTableItems,
  activeTableSubtotal,
  addItemToActiveTable,
  updateActiveTableItemQty,
  clearActiveTableOrder,
} from '../../services/waiterTableSession'

const props = withDefaults(
  defineProps<{
    activeRole?: string
  }>(),
  {
    activeRole: 'OWNER',
  }
)

const emit = defineEmits<{
  'back-to-tables': []
  'order-submitted': [payload: { tableId: string; total: number; count: number }]
}>()

const { locale } = useI18n()

const normalizedRole = computed(() => String(props.activeRole ?? 'OWNER').toUpperCase())
const isOwner = computed(() => normalizedRole.value === 'OWNER')

const searchQuery = ref('')
const selectedCategory = ref<'ALL' | MenuCategory>('ALL')
const onlyAvailable = ref(false)
const feedbackMessage = ref('')
const showOwnerForm = ref(true)
const ownerFormRef = ref<HTMLFormElement | null>(null)

// State pilihan add-on per item untuk WAITER
const selectedAddonsByItem = ref<Record<string, string[]>>({})

// State form CRUD untuk OWNER
const editingId = ref<string | null>(null)
const formName = ref('')
const formSku = ref('')
const formCategory = ref<MenuCategory>('Coffee')
const formStation = ref<MenuStation>('Bar')
const formPrice = ref<number>(25000)
const formAvailable = ref(true)
const formPreOrder = ref(true)
const formNoteId = ref('')
const formNoteEn = ref('')
const formAddons = ref<MenuAddon[]>([])
const newAddonName = ref('')
const newAddonPrice = ref<number>(5000)

const categories: Array<'ALL' | MenuCategory> = ['ALL', 'Coffee', 'Resto', 'Pastry', 'Beverage']
const editableCategories: MenuCategory[] = ['Coffee', 'Resto', 'Pastry', 'Beverage']
const stations: MenuStation[] = ['Bar', 'Kitchen', 'Pastry']

function formatAddonNames(addons?: Array<{ name: string }>): string { return (addons ?? []).map((a) => a.name).join(', ') }


onMounted(() => {
  try {
    if (typeof window !== 'undefined' && !window.localStorage.getItem('nadira_owner_menu_v1')) {
      saveOwnerMenu(ownerMenuItems.value)
    }
  } catch {
    // Abaikan jika storage diblokir browser
  }
})

function formatRp(value: number): string {
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    maximumFractionDigits: 0,
  }).format(Math.max(0, Number(value) || 0))
}


const catalogStats = computed(() => {
  const total = ownerMenuItems.value.length
  const available = ownerMenuItems.value.filter((i) => i.available).length
  const soldOut = total - available
  const withAddons = ownerMenuItems.value.filter((i) => i.addons.length > 0).length
  return { total, available, soldOut, withAddons }
})

const filteredItems = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  return ownerMenuItems.value.filter((item) => {
    if (selectedCategory.value !== 'ALL' && item.category !== selectedCategory.value) return false
    if (!isOwner.value && onlyAvailable.value && !item.available) return false
    if (!q) return true
    return (
      item.name.toLowerCase().includes(q) ||
      item.sku.toLowerCase().includes(q) ||
      item.category.toLowerCase().includes(q) ||
      item.station.toLowerCase().includes(q)
    )
  })
})

function toggleWaiterAddon(itemId: string, addonId: string): void {
  const current = selectedAddonsByItem.value[itemId] ?? []
  const exists = current.includes(addonId)
  selectedAddonsByItem.value = {
    ...selectedAddonsByItem.value,
    [itemId]: exists ? current.filter((id) => id !== addonId) : [...current, addonId],
  }
}

function addCatalogItemToTable(item: MenuCatalogItem): void {
  if (!item.available) return
  const chosenIds = selectedAddonsByItem.value[item.id] ?? []
  const chosenAddons = item.addons.filter((ad) => chosenIds.includes(ad.id))
  const addonTotal = chosenAddons.reduce((sum, ad) => sum + ad.price, 0)
  addItemToActiveTable(activeTableId.value, {
    sku: item.sku,
    name: item.name,
    price: item.price + addonTotal,
    station: item.station,
    selectedAddons: chosenAddons,
  })
  feedbackMessage.value =
    locale.value === 'en'
      ? `Added ${item.name} to ${activeTableLabel.value}.`
      : `${item.name} ditambahkan ke ${activeTableLabel.value}.`
}

function submitTableOrder(): void {
  const items = activeTableItems.value
  if (items.length === 0) return
  const count = items.reduce((sum: number, row: { qty?: number }) => sum + (row.qty ?? 0), 0)
  const total = activeTableSubtotal.value
  emit('order-submitted', { tableId: activeTableId.value, total, count })
  clearActiveTableOrder(activeTableId.value)
  feedbackMessage.value =
    locale.value === 'en'
      ? `Order sent for ${activeTableLabel.value} (${formatRp(total)}).`
      : `Pesanan ${activeTableLabel.value} terkirim (${formatRp(total)}).`
}

function focusOwnerForm(): void {
  showOwnerForm.value = true
  requestAnimationFrame(() => {
    ownerFormRef.value?.scrollIntoView({ behavior: 'smooth', block: 'start' })
    const input = ownerFormRef.value?.querySelector('input[type="text"]') as HTMLInputElement | null
    input?.focus()
  })
}

function startCreateMenu(): void {
  editingId.value = null
  formName.value = ''
  formSku.value = `MN-${String(ownerMenuItems.value.length + 1).padStart(2, '0')}`
  formCategory.value = 'Coffee'
  formStation.value = 'Bar'
  formPrice.value = 25000
  formAvailable.value = true
  formPreOrder.value = true
  formNoteId.value = ''
  formNoteEn.value = ''
  formAddons.value = []
  newAddonName.value = ''
  newAddonPrice.value = 5000
  focusOwnerForm()
}

function startEditMenu(item: MenuCatalogItem): void {
  editingId.value = item.id
  formName.value = item.name
  formSku.value = item.sku
  formCategory.value = item.category
  formStation.value = item.station
  formPrice.value = item.price
  formAvailable.value = item.available
  formPreOrder.value = item.preOrderEligible
  formNoteId.value = item.noteId
  formNoteEn.value = item.noteEn
  formAddons.value = item.addons.map((a) => ({ ...a }))
  focusOwnerForm()
}

function addFormAddon(): void {
  const name = newAddonName.value.trim()
  if (!name) return
  formAddons.value.push({
    id: `AD-${Date.now()}-${formAddons.value.length + 1}`,
    name,
    price: Math.max(0, Number(newAddonPrice.value) || 0),
  })
  newAddonName.value = ''
  newAddonPrice.value = 5000
  focusOwnerForm()
}

function removeFormAddon(addonId: string): void {
  formAddons.value = formAddons.value.filter((a) => a.id !== addonId)
}

function saveMenuForm(): void {
  const trimmedName = formName.value.trim()
  if (!trimmedName) return
  const sku = (formSku.value.trim() || `MN-${Date.now()}`).toUpperCase()
  const record: MenuCatalogItem = {
    id: editingId.value ?? `MN-${Date.now()}`,
    sku,
    name: trimmedName,
    category: formCategory.value,
    station: formStation.value,
    price: Math.max(0, Number(formPrice.value) || 0),
    available: formAvailable.value,
    preOrderEligible: formPreOrder.value,
    noteId: formNoteId.value.trim() || 'Menu siap saji Nadira Cafe.',
    noteEn: formNoteEn.value.trim() || 'Freshly prepared at Nadira Cafe.',
    addons: formAddons.value.map((a) => ({ ...a })),
  }

  const next = editingId.value
    ? ownerMenuItems.value.map((item) => (item.id === editingId.value ? record : item))
    : [record, ...ownerMenuItems.value]

  saveOwnerMenu(next)
  feedbackMessage.value =
    locale.value === 'en'
      ? `Saved "${record.name}" to catalog.`
      : `Menu "${record.name}" tersimpan ke katalog.`
  startCreateMenu()
}

function toggleItemAvailability(item: MenuCatalogItem): void {
  const next = ownerMenuItems.value.map((row) =>
    row.id === item.id ? { ...row, available: !row.available } : row
  )
  saveOwnerMenu(next)
}

function deleteMenuItem(item: MenuCatalogItem): void {
  const next = ownerMenuItems.value.filter((row) => row.id !== item.id)
  saveOwnerMenu(next)
  if (editingId.value === item.id) {
    startCreateMenu()
  }
  feedbackMessage.value =
    locale.value === 'en' ? `Deleted "${item.name}".` : `Menu "${item.name}" dihapus.`
}

function handleResetSeed(): void {
  resetOwnerMenuSeed()
  startCreateMenu()
  feedbackMessage.value =
    locale.value === 'en' ? 'Catalog restored to default seed.' : 'Katalog dikembalikan ke data awal.'
}
</script>

<template>
  <section class="space-y-4">
    <!-- Banner Editorial -->
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-gradient-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-3 flex-col gap-2">
        <div class="flex flex-col gap-2">
          <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
            {{ isOwner ? 'NADIRA CAFE & RESTO · OWNER' : 'NADIRA CAFE & RESTO · WAITER' }}
          </p>
          <h2 class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]">
            {{
              isOwner
                ? (locale === 'en' ? 'Owner Menu & Add-On Catalog' : 'Katalog & Manajemen Menu Owner')
                : (locale === 'en' ? 'Table Order Catalog' : 'Katalog Pesanan Meja')
            }}
          </h2>
          <div class="mt-1 h-[2px] w-16 rounded-full bg-[#C99A6B]" />
          <p v-if="!isOwner" class="text-xs text-[#D8CBB8]">
            {{ `${locale === 'en' ? 'Active Table' : 'Meja Aktif'}: ${activeTableLabel}` }}
          </p>
        </div>
      </div>
    </div>






    <div
      v-if="isOwner"
      class="grid grid-cols-2 gap-3 sm:grid-cols-4"
    >
      <div class="rounded-xl border border-slate-200 bg-white p-3">
        <p class="text-[11px] font-medium uppercase tracking-wide text-slate-500">
          {{ locale === 'en' ? 'Total Menus' : 'Total Menu' }}
        </p>
        <p class="mt-1 text-xl font-semibold text-slate-900 tabular-nums">{{ catalogStats.total }}</p>
      </div>
      <div class="rounded-xl border border-slate-200 bg-white p-3">
        <p class="text-[11px] font-medium uppercase tracking-wide text-slate-500">
          {{ locale === 'en' ? 'Available' : 'Tersedia' }}
        </p>
        <p class="mt-1 text-xl font-semibold text-emerald-700 tabular-nums">{{ catalogStats.available }}</p>
      </div>
      <div class="rounded-xl border border-slate-200 bg-white p-3">
        <p class="text-[11px] font-medium uppercase tracking-wide text-slate-500">
          {{ locale === 'en' ? 'Sold Out' : 'Habis' }}
        </p>
        <p class="mt-1 text-xl font-semibold text-rose-600 tabular-nums">{{ catalogStats.soldOut }}</p>
      </div>
      <div class="rounded-xl border border-slate-200 bg-white p-3">
        <p class="text-[11px] font-medium uppercase tracking-wide text-slate-500">
          {{ locale === 'en' ? 'With Add-Ons' : 'Punya Add-On' }}
        </p>
        <p class="mt-1 text-xl font-semibold text-slate-900 tabular-nums">{{ catalogStats.withAddons }}</p>
      </div>
    </div>

    <!-- Panel CRUD Owner -->
    <form
      v-if="isOwner"
      class="grid gap-3 rounded-xl border border-slate-200 bg-white p-4 md:grid-cols-3"
      @submit.prevent="saveMenuForm"
    >
      <div>
        <label class="mb-1 block text-xs font-medium text-slate-600">
          {{ locale === 'en' ? 'Menu Name' : 'Nama Menu' }}
        </label>
        <input
          v-model="formName"
          type="text"
          required
          class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm"
          placeholder="Matcha Latte"
        />
      </div>
      <div>
        <label class="mb-1 block text-xs font-medium text-slate-600">SKU</label>
        <input
          v-model="formSku"
          type="text"
          required
          class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm uppercase"
          placeholder="COF-MTC"
        />
      </div>
      <div>
        <label class="mb-1 block text-xs font-medium text-slate-600">
          {{ locale === 'en' ? 'Price (IDR)' : 'Harga (IDR)' }}
        </label>
        <input
          v-model.number="formPrice"
          type="number"
          min="0"
          step="500"
          required
          class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm tabular-nums"
        />
      </div>

      <div>
        <label class="mb-1 block text-xs font-medium text-slate-600">
          {{ locale === 'en' ? 'Category' : 'Kategori' }}
        </label>
        <select v-model="formCategory" class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm">
          <option v-for="cat in editableCategories" :key="cat" :value="cat">{{ cat }}</option>
        </select>
      </div>
      <div>
        <label class="mb-1 block text-xs font-medium text-slate-600">Station</label>
        <select v-model="formStation" class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm">
          <option v-for="st in stations" :key="st" :value="st">{{ st }}</option>
        </select>
      </div>
      <div class="flex items-end gap-4 pb-2">
        <label class="flex items-center gap-2 text-sm text-slate-700">
          <input v-model="formAvailable" type="checkbox" />
          {{ locale === 'en' ? 'Available' : 'Tersedia' }}
        </label>
        <label class="flex items-center gap-2 text-sm text-slate-700">
          <input v-model="formPreOrder" type="checkbox" />
          Pre-Order
        </label>
      </div>

      <div>
        <label class="mb-1 block text-xs font-medium text-slate-600">
          {{ locale === 'en' ? 'Note (ID)' : 'Catatan (ID)' }}
        </label>
        <input
          v-model="formNoteId"
          type="text"
          class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm"
          placeholder="Deskripsi singkat menu (Indonesia)"
        />
      </div>
      <div class="md:col-span-2">
        <label class="mb-1 block text-xs font-medium text-slate-600">
          {{ locale === 'en' ? 'Note (EN)' : 'Catatan (EN)' }}
        </label>
        <input
          v-model="formNoteEn"
          type="text"
          class="w-full rounded-lg border border-slate-300 px-3 py-2 text-sm"
          placeholder="Short menu description (English)"
        />
      </div>

      <!-- Kelola Add-On Menu -->
      <div class="space-y-2 rounded-lg border border-slate-200 bg-slate-50 p-3 md:col-span-3">
        <div class="flex flex-wrap items-end gap-2">
          <div class="flex-1 min-w-[180px]">
            <label class="mb-1 block text-xs font-medium text-slate-600">
              {{ locale === 'en' ? 'Add-On Name' : 'Nama Add-On' }}
            </label>
            <input
              v-model="newAddonName"
              type="text"
              class="w-full rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-sm"
              placeholder="Oat Milk / Extra Shot"
            />
          </div>
          <div class="w-40">
            <label class="mb-1 block text-xs font-medium text-slate-600">
              {{ locale === 'en' ? 'Add-On Price' : 'Harga Add-On' }}
            </label>
            <input
              v-model.number="newAddonPrice"
              type="number"
              min="0"
              step="500"
              class="w-full rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-sm tabular-nums"
            />
          </div>
          <button
            type="button"
            class="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-sm font-medium text-slate-800 hover:bg-slate-100"
            @click="addFormAddon"
          >
            {{ locale === 'en' ? '+ Add-On' : '+ Add-On' }}
          </button>
        </div>

        <div v-if="formAddons.length" class="flex flex-wrap gap-2">
          <span
            v-for="ad in formAddons"
            :key="ad.id"
            class="inline-flex items-center gap-2 rounded-full border border-slate-300 bg-white px-3 py-1 text-xs text-slate-700"
          >
            {{ ad.name }} (+{{ formatRp(ad.price) }})
            <button
              type="button"
              class="font-semibold text-rose-600 hover:text-rose-800"
              @click="removeFormAddon(ad.id)"
            >
              x
            </button>
          </span>
        </div>
      </div>

      <div class="flex justify-end gap-2 md:col-span-3">
        <button
          type="submit"
          class="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-700"
        >
          {{
            editingId
              ? (locale === 'en' ? 'Update Menu' : 'Simpan Perubahan')
              : (locale === 'en' ? 'Create Menu' : 'Simpan Menu Baru')
          }}
        </button>
      </div>
    </form>

    <!-- Filter & Pencarian -->
    <div class="flex flex-wrap items-center justify-between gap-3">
      <div class="flex flex-wrap gap-1.5">
        <button
          v-for="cat in categories"
          :key="cat"
          type="button"
          class="rounded-full px-3 py-1 text-xs font-medium"
          :class="
            selectedCategory === cat
              ? 'bg-slate-900 text-white'
              : 'border border-slate-300 bg-white text-slate-700 hover:bg-slate-50'
          "
          @click="selectedCategory = cat"
        >
          {{ cat === 'ALL' ? (locale === 'en' ? 'All' : 'Semua') : cat }}
        </button>
      </div>

      <div class="flex items-center gap-3">
        <label v-if="!isOwner" class="flex items-center gap-1.5 text-xs text-slate-700">
          <input v-model="onlyAvailable" type="checkbox" />
          {{ locale === 'en' ? 'Available only' : 'Hanya tersedia' }}
        </label>
        <input
          v-model="searchQuery"
          type="search"
          class="rounded-lg border border-slate-300 bg-white px-3 py-1.5 text-sm"
          :placeholder="locale === 'en' ? 'Search menu or SKU...' : 'Cari menu atau SKU...'"
        />
      </div>
    </div>

    <div class="grid gap-4 lg:grid-cols-3">
      <!-- Daftar Katalog -->
      <div class="grid gap-3 sm:grid-cols-2" :class="isOwner ? 'lg:col-span-3' : 'lg:col-span-2'">
        <article
          v-for="item in filteredItems"
          :key="item.id"
          class="flex flex-col justify-between rounded-xl border border-slate-200 bg-white p-4"
        >
          <div class="space-y-2">
            <div class="flex items-start justify-between gap-2">
              <div>
                <span class="text-[11px] font-medium uppercase tracking-wide text-slate-500">
                  {{ item.sku }} · {{ item.category }} · {{ item.station }}
                </span>
                <h3 class="text-base font-semibold text-slate-900">{{ item.name }}</h3>
              </div>
              <span class="text-sm font-semibold text-slate-900 tabular-nums">
                {{ formatRp(item.price) }}
              </span>
            </div>

            <p class="text-xs text-slate-600">
              {{ locale === 'en' ? item.noteEn : item.noteId }}
            </p>

            <!-- Add-On per Item -->
            <div v-if="item.addons.length" class="space-y-1 pt-1">
              <p class="text-[11px] font-medium text-slate-500">Add-On</p>
              <div class="flex flex-wrap gap-1.5">
                <template v-if="isOwner">
                  <span
                    v-for="ad in item.addons"
                    :key="ad.id"
                    class="rounded-md bg-slate-100 px-2 py-0.5 text-[11px] text-slate-700 tabular-nums"
                  >
                    {{ ad.name }} +{{ formatRp(ad.price) }}
                  </span>
                </template>
                <template v-else>
                  <button
                    v-for="ad in item.addons"
                    :key="ad.id"
                    type="button"
                    class="rounded-md border px-2 py-0.5 text-[11px] tabular-nums"
                    :class="
                      (selectedAddonsByItem[item.id] ?? []).includes(ad.id)
                        ? 'border-slate-900 bg-slate-900 text-white'
                        : 'border-slate-300 bg-white text-slate-700'
                    "
                    @click="toggleWaiterAddon(item.id, ad.id)"
                  >
                    {{ ad.name }} +{{ formatRp(ad.price) }}
                  </button>
                </template>
              </div>
            </div>
          </div>

          <div class="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-slate-100 pt-3">
            <span
              class="text-xs font-medium"
              :class="item.available ? 'text-emerald-700' : 'text-rose-600'"
            >
              {{
                item.available
                  ? (locale === 'en' ? 'Available' : 'Tersedia')
                  : (locale === 'en' ? 'Sold Out' : 'Habis')
              }}
            </span>

            <div v-if="isOwner" class="flex items-center gap-1.5">
              <button
                type="button"
                class="rounded-md border border-slate-300 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50"
                @click="toggleItemAvailability(item)"
              >
                {{ locale === 'en' ? 'Toggle Stock' : 'Ubah Stok' }}
              </button>
              <button
                type="button"
                class="rounded-md border border-slate-300 px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50"
                @click="startEditMenu(item)"
              >
                {{ locale === 'en' ? 'Edit' : 'Edit' }}
              </button>
              <button
                type="button"
                class="rounded-md border border-rose-200 px-2.5 py-1 text-xs font-medium text-rose-600 hover:bg-rose-50"
                @click="deleteMenuItem(item)"
              >
                {{ locale === 'en' ? 'Delete' : 'Hapus' }}
              </button>
            </div>

            <button
              v-else
              type="button"
              :disabled="!item.available"
              class="rounded-lg bg-slate-900 px-3 py-1.5 text-xs font-medium text-white hover:bg-slate-800 disabled:cursor-not-allowed disabled:opacity-40"
              @click="addCatalogItemToTable(item)"
            >
              {{ locale === 'en' ? '+ Add to Table' : '+ Tambah ke Meja' }}
            </button>
          </div>
        </article>
      </div>

      <!-- Panel Draft Pesanan Meja (WAITER) -->
      <aside
        v-if="!isOwner"
        class="h-fit space-y-3 rounded-xl border border-slate-200 bg-white p-4"
      >
        <div class="flex items-center justify-between">
          <h3 class="text-sm font-semibold text-slate-900">
            {{ activeTableLabel }}
          </h3>
          <button
            v-if="activeTableItems.length"
            type="button"
            class="text-xs text-rose-600 hover:underline"
            @click="clearActiveTableOrder(activeTableId)"
          >
            {{ locale === 'en' ? 'Clear' : 'Kosongkan' }}
          </button>
        </div>

        <p v-if="!activeTableItems.length" class="text-xs text-slate-500">
          {{ locale === 'en' ? 'No items in table draft yet.' : 'Belum ada item di draft meja.' }}
        </p>

        <ul v-else class="divide-y divide-slate-100">
          <li v-for="row in activeTableItems" :key="row.sku + JSON.stringify(row.selectedAddons ?? [])" class="py-2">
            <div class="flex items-center justify-between gap-2 text-xs font-medium text-slate-900">
              <span>{{ row.name }}</span>
              <span class="tabular-nums">{{ formatRp(row.price * row.qty) }}</span>
            </div>
            <p v-if="row.selectedAddons?.length" class="text-[11px] text-slate-500">
              + {{ formatAddonNames(row.selectedAddons) }}
            </p>
            <div class="mt-1.5 flex items-center gap-2">
              <button
                type="button"
                class="h-6 w-6 rounded border border-slate-300 text-xs"
                @click="updateActiveTableItemQty(activeTableId, row.sku, row.qty - 1)"
              >
                -
              </button>
              <span class="text-xs tabular-nums">{{ row.qty }}</span>
              <button
                type="button"
                class="h-6 w-6 rounded border border-slate-300 text-xs"
                @click="updateActiveTableItemQty(activeTableId, row.sku, row.qty + 1)"
              >
                +
              </button>
            </div>
          </li>
        </ul>

        <div class="flex items-center justify-between border-t border-slate-200 pt-3 text-sm font-semibold">
          <span>Total</span>
          <span class="tabular-nums">{{ formatRp(activeTableSubtotal) }}</span>
        </div>

        <button
          type="button"
          :disabled="!activeTableItems.length"
          class="w-full rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-700 disabled:cursor-not-allowed disabled:opacity-40"
          @click="submitTableOrder"
        >
          {{ locale === 'en' ? 'Send Order to Station' : 'Kirim Pesanan ke Station' }}
        </button>
      </aside>
    </div>
  
    <!-- [Oultra29] Banner Bawah Katalog Menu -->
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-gradient-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-5 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-36 w-36 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div class="flex flex-col gap-1">
          <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
            {{ isOwner ? 'AKSI KATALOG OWNER' : 'NAVIGASI MEJA WAITER' }}
          </p>
          <p class="text-sm text-[#EFE6D8]">
            {{
              isOwner
                ? (locale === 'en' ? 'Add new menu items or restore initial seed catalog.' : 'Tambah menu baru atau kembalikan katalog ke data awal.')
                : (locale === 'en' ? 'Return to the floor map to switch active tables.' : 'Kembali ke denah lantai untuk mengganti meja aktif.')
            }}
          </p>
        </div>

        <div class="flex flex-wrap items-center gap-2">
          <button
            v-if="!isOwner"
            type="button"
            class="rounded-xl border border-[#5B4634] bg-[#2D2016]/85 px-4 py-2 text-sm font-medium text-[#EFE6D8] transition hover:border-[#8C6D4F] hover:bg-[#3A291C]"
            @click="emit('back-to-tables')"
          >
            {{ locale === 'en' ? 'Back to Floor' : 'Kembali ke Denah' }}
          </button>
          <button
            v-if="isOwner"
            type="button"
            class="rounded-xl bg-[#EAB308] px-4 py-2 text-sm font-semibold text-[#1E140B] transition hover:bg-[#FACC15]"
            @click="startCreateMenu"
          >
            {{ locale === 'en' ? '+ New Menu' : '+ Tambah Menu' }}
          </button>
          <button
            v-if="isOwner"
            type="button"
            class="rounded-xl border border-[#5B4634] bg-[#2D2016]/85 px-4 py-2 text-sm font-medium text-[#EFE6D8] transition hover:border-[#8C6D4F] hover:bg-[#3A291C]"
            @click="handleResetSeed"
          >
            {{ locale === 'en' ? 'Reset Seed' : 'Reset Awal' }}
          </button>
        </div>
      </div>
    </div>
</section>
</template>