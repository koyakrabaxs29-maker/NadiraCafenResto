// [Oultra29] Master katalog menu & add-on Nadira Cafe (Owner CRUD -> Waiter Catalog)
import { ref } from 'vue'

export type MenuCategory = 'Coffee' | 'Resto' | 'Pastry' | 'Beverage'
export type MenuStation = 'Bar' | 'Kitchen' | 'Pastry'

export interface MenuAddon {
  id: string
  name: string
  price: number
}

export interface MenuCatalogItem {
  id: string
  sku: string
  name: string
  category: MenuCategory
  station: MenuStation
  price: number
  available: boolean
  preOrderEligible: boolean
  noteId: string
  noteEn: string
  addons: MenuAddon[]
}

export const OWNER_MENU_STORAGE_KEY = 'nadira_owner_menu_v1'

export const DEFAULT_OWNER_MENU: MenuCatalogItem[] = [
  {
    id: 'MN-01',
    sku: 'COF-AREN',
    name: 'Kopi Susu Gula Aren',
    category: 'Coffee',
    station: 'Bar',
    price: 28000,
    available: true,
    preOrderEligible: true,
    noteId: 'Espresso house blend, susu segar, gula aren cair.',
    noteEn: 'House blend espresso, fresh milk, palm sugar syrup.',
    addons: [
      { id: 'AD-OAT', name: 'Oat Milk', price: 8000 },
      { id: 'AD-SHOT', name: 'Extra Espresso Shot', price: 6000 },
    ],
  },
  {
    id: 'MN-02',
    sku: 'COF-V60',
    name: 'V60 House Blend',
    category: 'Coffee',
    station: 'Bar',
    price: 32000,
    available: true,
    preOrderEligible: true,
    noteId: 'Manual brew clean notes, cocok panas atau es.',
    noteEn: 'Clean manual pour-over notes, served hot or iced.',
    addons: [{ id: 'AD-ICE', name: 'Extra Ice Cup', price: 3000 }],
  },
  {
    id: 'MN-03',
    sku: 'RST-KEC',
    name: 'Nasi Goreng Kecombrang',
    category: 'Resto',
    station: 'Kitchen',
    price: 48000,
    available: true,
    preOrderEligible: true,
    noteId: 'Wangi kecombrang segar dengan telur mata sapi & acar.',
    noteEn: 'Fragrant torch ginger fried rice with fried egg & pickles.',
    addons: [
      { id: 'AD-EGG', name: 'Telur Mata Sapi Extra', price: 7000 },
      { id: 'AD-SAMBAL', name: 'Sambal Kecombrang Extra', price: 5000 },
    ],
  },
  {
    id: 'MN-04',
    sku: 'RST-AGL',
    name: 'Pasta Aglio e Olio',
    category: 'Resto',
    station: 'Kitchen',
    price: 52000,
    available: true,
    preOrderEligible: false,
    noteId: 'Bawang putih tumis, cabai kering, minyak zaitun, parmesan.',
    noteEn: 'Sauteed garlic, chili flakes, olive oil, parmesan.',
    addons: [{ id: 'AD-CHICKEN', name: 'Grilled Chicken Slice', price: 16000 }],
  },
  {
    id: 'MN-05',
    sku: 'PST-CRS',
    name: 'Butter Croissant',
    category: 'Pastry',
    station: 'Pastry',
    price: 26000,
    available: true,
    preOrderEligible: true,
    noteId: 'Lapisan renyah beraroma mentega, panggang pagi hari.',
    noteEn: 'Flaky butter layers, baked fresh every morning.',
    addons: [{ id: 'AD-JAM', name: 'Berry Jam Dip', price: 6000 }],
  },
  {
    id: 'MN-06',
    sku: 'PST-BSQ',
    name: 'Basque Burnt Cheesecake',
    category: 'Pastry',
    station: 'Pastry',
    price: 38000,
    available: false,
    preOrderEligible: true,
    noteId: 'Tekstur lembut berkaramel, stok terbatas.',
    noteEn: 'Creamy caramelized center, limited batch.',
    addons: [],
  },
]

function normalizeMenu(rawList: unknown): MenuCatalogItem[] {
  if (!Array.isArray(rawList) || rawList.length === 0) {
    return DEFAULT_OWNER_MENU.map((item) => ({ ...item, addons: [...item.addons] }))
  }
  const fallbackBySku = new Map(DEFAULT_OWNER_MENU.map((item) => [item.sku, item]))
  return rawList.map((entry, idx) => {
    const obj = (entry && typeof entry === 'object' ? entry : {}) as Record<string, unknown>
    const sku = String(obj.sku ?? `MN-${idx + 1}`).toUpperCase()
    const fallback = fallbackBySku.get(sku)
    const rawCategory = String(obj.category ?? fallback?.category ?? 'Coffee')
    const category: MenuCategory =
      rawCategory === 'Coffee' || rawCategory === 'Resto' || rawCategory === 'Pastry' || rawCategory === 'Beverage'
        ? rawCategory
        : 'Coffee'
    const rawStation = String(obj.station ?? fallback?.station ?? 'Bar')
    const station: MenuStation =
      rawStation === 'Bar' || rawStation === 'Kitchen' || rawStation === 'Pastry'
        ? rawStation
        : 'Bar'
    const rawAddons = Array.isArray(obj.addons) ? obj.addons : fallback?.addons ?? []
    const addons: MenuAddon[] = rawAddons
      .map((ad, aIdx) => {
        const aObj = (ad && typeof ad === 'object' ? ad : {}) as Record<string, unknown>
        const name = String(aObj.name ?? '').trim()
        if (!name) return null
        return {
          id: String(aObj.id ?? `AD-${idx + 1}-${aIdx + 1}`),
          name,
          price: Math.max(0, Number(aObj.price ?? 0) || 0),
        }
      })
      .filter((ad): ad is MenuAddon => ad !== null)

    return {
      id: String(obj.id ?? fallback?.id ?? `MN-${idx + 1}`),
      sku,
      name: String(obj.name ?? fallback?.name ?? sku),
      category,
      station,
      price: Math.max(0, Number(obj.price ?? fallback?.price ?? 0) || 0),
      available: typeof obj.available === 'boolean' ? obj.available : (fallback?.available ?? true),
      preOrderEligible:
        typeof obj.preOrderEligible === 'boolean'
          ? obj.preOrderEligible
          : (fallback?.preOrderEligible ?? false),
      noteId: String(obj.noteId ?? fallback?.noteId ?? 'Menu siap saji Nadira Cafe.'),
      noteEn: String(obj.noteEn ?? fallback?.noteEn ?? 'Freshly prepared at Nadira Cafe.'),
      addons,
    }
  })
}

function readStoredMenu(): MenuCatalogItem[] {
  try {
    const raw = localStorage.getItem(OWNER_MENU_STORAGE_KEY)
    if (!raw) return normalizeMenu(null)
    return normalizeMenu(JSON.parse(raw))
  } catch {
    return normalizeMenu(null)
  }
}

export const ownerMenuItems = ref<MenuCatalogItem[]>(readStoredMenu())

export function saveOwnerMenu(nextItems: MenuCatalogItem[]): void {
  ownerMenuItems.value = normalizeMenu(nextItems)
  try {
    localStorage.setItem(OWNER_MENU_STORAGE_KEY, JSON.stringify(ownerMenuItems.value))
  } catch {
    // Abaikan error kuota storage
  }
}

export function resetOwnerMenuSeed(): void {
  saveOwnerMenu(DEFAULT_OWNER_MENU)
}