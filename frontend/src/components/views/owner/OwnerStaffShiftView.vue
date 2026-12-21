<script setup lang="ts">
// [Oultra29] Manajemen Staf: daftar staf, absensi shift, dan CRUD akun (khusus OWNER)
import { computed, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'

type StaffRole = 'WAITER' | 'CASHIER' | 'KITCHEN' | 'BAR'
type AttendanceStatus = 'PRESENT' | 'LATE' | 'LEAVE' | 'OFF'

interface StaffAccount {
  id: string
  name: string
  username: string
  role: StaffRole
  zoneOrStation: string
  shiftLabel: string
  attendance: AttendanceStatus
  checkInTime: string
  active: boolean
}

const props = withDefaults(
  defineProps<{
    role: string
  }>(),
  {
    role: 'OWNER',
  }
)

const { t, locale } = useI18n()

const STORAGE_KEY = 'nadira_staff_accounts_v1'
const isOwner = computed(() => String(props.role ?? '').toUpperCase() === 'OWNER')

const seedAccounts = (): StaffAccount[] => [
  {
    id: 'STF-01',
    name: 'Raka',
    username: 'raka.waiter',
    role: 'WAITER',
    zoneOrStation: 'T-01..T-15',
    shiftLabel: 'Shift Pagi (08:00 - 16:00)',
    attendance: 'PRESENT',
    checkInTime: '07:55',
    active: true,
  },
  {
    id: 'STF-02',
    name: 'Nadia',
    username: 'nadia.waiter',
    role: 'WAITER',
    zoneOrStation: 'T-16..T-30',
    shiftLabel: 'Shift Siang (14:00 - 22:00)',
    attendance: 'PRESENT',
    checkInTime: '13:52',
    active: true,
  },
  {
    id: 'STF-03',
    name: 'Kasir Shift',
    username: 'kasir.pos',
    role: 'CASHIER',
    zoneOrStation: 'POS Utama',
    shiftLabel: 'Shift Pagi (08:00 - 16:00)',
    attendance: 'PRESENT',
    checkInTime: '07:58',
    active: true,
  },
  {
    id: 'STF-04',
    name: 'Sari',
    username: 'sari.kitchen',
    role: 'KITCHEN',
    zoneOrStation: 'Dapur',
    shiftLabel: 'Shift Pagi (08:00 - 16:00)',
    attendance: 'LATE',
    checkInTime: '08:14',
    active: true,
  },
  {
    id: 'STF-05',
    name: 'Aldi',
    username: 'aldi.bar',
    role: 'BAR',
    zoneOrStation: 'Bar',
    shiftLabel: 'Shift Siang (14:00 - 22:00)',
    attendance: 'OFF',
    checkInTime: '-',
    active: true,
  },
]

const loadAccounts = (): StaffAccount[] => {
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY)
    if (!raw) return seedAccounts()
    const parsed = JSON.parse(raw)
    if (!Array.isArray(parsed) || parsed.length === 0) return seedAccounts()
    return parsed as StaffAccount[]
  } catch {
    return seedAccounts()
  }
}

const staffAccounts = ref<StaffAccount[]>(loadAccounts())

watch(
  staffAccounts,
  (val) => {
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(val))
    } catch {
      // Abaikan kegagalan storage pada mode terbatas
    }
  },
  { deep: true }
)

const roleFilter = ref<'ALL' | StaffRole>('ALL')
const searchQuery = ref('')
const feedbackMessage = ref('')

// Form CRUD akun staf (Owner)
const editingId = ref<string | null>(null)
const formName = ref('')
const formUsername = ref('')
const formRole = ref<StaffRole>('WAITER')
const formZone = ref('T-01..T-15')
const formShift = ref('Shift Pagi (08:00 - 16:00)')
const formActive = ref(true)

const stats = computed(() => {
  const total = staffAccounts.value.length
  const present = staffAccounts.value.filter((s) => s.attendance === 'PRESENT').length
  const late = staffAccounts.value.filter((s) => s.attendance === 'LATE').length
  const activeAccounts = staffAccounts.value.filter((s) => s.active).length
  return { total, present, late, activeAccounts }
})

const filteredAccounts = computed(() => {
  const q = searchQuery.value.trim().toLowerCase()
  return staffAccounts.value.filter((item) => {
    const matchesRole = roleFilter.value === 'ALL' || item.role === roleFilter.value
    const matchesQuery =
      !q ||
      item.name.toLowerCase().includes(q) ||
      item.username.toLowerCase().includes(q) ||
      item.zoneOrStation.toLowerCase().includes(q)
    return matchesRole && matchesQuery
  })
})

const resetForm = () => {
  editingId.value = null
  formName.value = ''
  formUsername.value = ''
  formRole.value = 'WAITER'
  formZone.value = 'T-01..T-15'
  formShift.value = 'Shift Pagi (08:00 - 16:00)'
  formActive.value = true
}

const startEditAccount = (account: StaffAccount) => {
  if (!isOwner.value) return
  editingId.value = account.id
  formName.value = account.name
  formUsername.value = account.username
  formRole.value = account.role
  formZone.value = account.zoneOrStation
  formShift.value = account.shiftLabel
  formActive.value = account.active
  feedbackMessage.value = ''
}

const saveAccount = () => {
  if (!isOwner.value) return
  const cleanName = formName.value.trim()
  const cleanUsername = formUsername.value.trim().toLowerCase().replace(/\s+/g, '.')
  if (!cleanName || !cleanUsername) {
    feedbackMessage.value =
      locale.value === 'en' ? 'Name and username are required.' : 'Nama dan username staf wajib diisi.'
    return
  }

  if (editingId.value) {
    staffAccounts.value = staffAccounts.value.map((item) =>
      item.id === editingId.value
        ? {
            ...item,
            name: cleanName,
            username: cleanUsername,
            role: formRole.value,
            zoneOrStation: formZone.value.trim() || '-',
            shiftLabel: formShift.value.trim() || 'Shift Reguler',
            active: formActive.value,
          }
        : item
    )
    feedbackMessage.value =
      locale.value === 'en' ? `Updated account for ${cleanName}.` : `Akun staf ${cleanName} diperbarui.`
  } else {
    const nextNum = staffAccounts.value.length + 1
    const newAccount: StaffAccount = {
      id: `STF-${String(nextNum).padStart(2, '0')}-${Date.now().toString().slice(-3)}`,
      name: cleanName,
      username: cleanUsername,
      role: formRole.value,
      zoneOrStation: formZone.value.trim() || '-',
      shiftLabel: formShift.value.trim() || 'Shift Reguler',
      attendance: 'PRESENT',
      checkInTime: new Date().toTimeString().slice(0, 5),
      active: formActive.value,
    }
    staffAccounts.value = [newAccount, ...staffAccounts.value]
    feedbackMessage.value =
      locale.value === 'en' ? `Created account for ${cleanName}.` : `Akun staf ${cleanName} berhasil dibuat.`
  }

  resetForm()
}

const deleteAccount = (account: StaffAccount) => {
  if (!isOwner.value) return
  const confirmed = window.confirm(
    locale.value === 'en'
      ? `Delete staff account "${account.name}" (${account.username})?`
      : `Hapus akun staf "${account.name}" (${account.username})?`
  )
  if (!confirmed) return
  staffAccounts.value = staffAccounts.value.filter((item) => item.id !== account.id)
  if (editingId.value === account.id) {
    resetForm()
  }
  feedbackMessage.value =
    locale.value === 'en' ? `Deleted account ${account.username}.` : `Akun ${account.username} dihapus.`
}

const setAttendance = (accountId: string, status: AttendanceStatus) => {
  if (!isOwner.value) return
  const nowTime = new Date().toTimeString().slice(0, 5)
  staffAccounts.value = staffAccounts.value.map((item) => {
    if (item.id !== accountId) return item
    return {
      ...item,
      attendance: status,
      checkInTime: status === 'OFF' ? '-' : item.checkInTime === '-' ? nowTime : item.checkInTime,
    }
  })
}

const resetSeedAccounts = () => {
  if (!isOwner.value) return
  staffAccounts.value = seedAccounts()
  resetForm()
  feedbackMessage.value =
    locale.value === 'en' ? 'Staff accounts restored to seed data.' : 'Data staf dikembalikan ke seed awal.'
}

const attendanceLabel = (status: AttendanceStatus) => {
  if (locale.value === 'en') {
    return status === 'PRESENT' ? 'Present' : status === 'LATE' ? 'Late' : status === 'LEAVE' ? 'Leave' : 'Off'
  }
  return status === 'PRESENT' ? 'Hadir' : status === 'LATE' ? 'Terlambat' : status === 'LEAVE' ? 'Izin' : 'Libur'
}
</script>

<template>
  <section class="space-y-6">
    <!-- [Oultra29] Banner Editorial Manajemen Staf -->
    <div class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-linear-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm">
      <div class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl" />
      <div class="relative flex flex-col gap-2">
        <p class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]">
          Nadira Cafe &amp; Resto · {{ role }}
        </p>
        <h2 class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]">
          {{ t('staffView.title') }}
        </h2>
        <div class="mt-1 h-0.5 w-16 rounded-full bg-[#C99A6B]" />
      </div>
    </div>

    <!-- Ringkasan KPI Staf & Absensi -->
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-[11px] font-semibold uppercase tracking-wider text-stone-400">
          {{ locale === 'en' ? 'Total Staff' : 'Total Staf' }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-stone-900">{{ stats.total }}</p>
      </div>
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-[11px] font-semibold uppercase tracking-wider text-stone-400">
          {{ locale === 'en' ? 'Present Today' : 'Hadir Shift' }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-emerald-800">{{ stats.present }}</p>
      </div>
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-[11px] font-semibold uppercase tracking-wider text-stone-400">
          {{ locale === 'en' ? 'Late' : 'Terlambat' }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-amber-700">{{ stats.late }}</p>
      </div>
      <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
        <p class="text-[11px] font-semibold uppercase tracking-wider text-stone-400">
          {{ locale === 'en' ? 'Active Accounts' : 'Akun Aktif' }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-stone-900">{{ stats.activeAccounts }}</p>
      </div>
    </div>

    <!-- Badge Shift Referensi & Subtitle -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs space-y-3">
      <div class="rounded-xl border border-[#DFD4C8] bg-[#FAF7F4] px-4 py-3 text-xs">
        <div class="flex flex-wrap items-center justify-between gap-2">
          <span class="font-mono font-bold text-[#6E492B]">AKUN SHIFT ({{ role }}):</span>
          <div class="flex flex-wrap gap-1.5">
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Raka · WAITER (T-01..T-15)</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Nadia · WAITER (T-16..T-30)</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">{{ t('ledger.cashierShiftBadge') }}</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Sari · KITCHEN (Dapur)</span>
            <span class="rounded-full border border-[#DFD4C8] bg-white px-2.5 py-0.5 text-[#3B2A1E]">Aldi · BAR (Bar)</span>
          </div>
        </div>
      </div>
      <p class="text-sm text-stone-600">{{ t('staffView.subtitle') }}</p>
    </div>

    <!-- Form Manajemen Akun Staf (Khusus Owner) -->
    <form
      v-if="isOwner"
      class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs space-y-4"
      @submit.prevent="saveAccount"
    >
      <div class="flex flex-wrap items-center justify-between gap-2 border-b border-stone-100 pb-3">
        <div>
          <h3 class="text-base font-semibold text-stone-900">
            {{
              editingId
                ? (locale === 'en' ? 'Edit Staff Account' : 'Ubah Akun Staf')
                : (locale === 'en' ? 'Create Staff Account' : 'Buat Akun Staf Baru')
            }}
          </h3>
          <p class="text-xs text-stone-500">
            {{ locale === 'en' ? 'Owner can create, update, and delete staff accounts.' : 'Owner dapat membuat, mengubah, dan menghapus akun staf.' }}
          </p>
        </div>
        <button
          type="button"
          class="rounded-xl border border-stone-300 bg-white px-3 py-1.5 text-xs font-medium text-stone-700 transition hover:bg-stone-50"
          @click="resetSeedAccounts"
        >
          {{ locale === 'en' ? 'Reset Seed' : 'Reset Awal' }}
        </button>
      </div>

      <div class="grid grid-cols-1 gap-4 md:grid-cols-3">
        <div>
          <label class="block text-xs font-medium text-stone-700">
            {{ locale === 'en' ? 'Staff Name' : 'Nama Staf' }}
          </label>
          <input
            v-model="formName"
            type="text"
            placeholder="Contoh: Bima"
            class="mt-1 w-full rounded-xl border border-stone-300 px-3 py-2 text-sm text-stone-900 focus:border-stone-500 focus:outline-none"
          />
        </div>
        <div>
          <label class="block text-xs font-medium text-stone-700">Username</label>
          <input
            v-model="formUsername"
            type="text"
            placeholder="bima.waiter"
            class="mt-1 w-full rounded-xl border border-stone-300 px-3 py-2 text-sm text-stone-900 focus:border-stone-500 focus:outline-none"
          />
        </div>
        <div>
          <label class="block text-xs font-medium text-stone-700">
            {{ locale === 'en' ? 'Role' : 'Peran' }}
          </label>
          <select
            v-model="formRole"
            class="mt-1 w-full rounded-xl border border-stone-300 bg-white px-3 py-2 text-sm text-stone-900 focus:border-stone-500 focus:outline-none"
          >
            <option value="WAITER">WAITER</option>
            <option value="CASHIER">CASHIER</option>
            <option value="KITCHEN">KITCHEN</option>
            <option value="BAR">BAR</option>
          </select>
        </div>
        <div>
          <label class="block text-xs font-medium text-stone-700">
            {{ locale === 'en' ? 'Zone / Station' : 'Zona / Station' }}
          </label>
          <input
            v-model="formZone"
            type="text"
            placeholder="T-01..T-15 / Dapur / Bar"
            class="mt-1 w-full rounded-xl border border-stone-300 px-3 py-2 text-sm text-stone-900 focus:border-stone-500 focus:outline-none"
          />
        </div>
        <div>
          <label class="block text-xs font-medium text-stone-700">Shift</label>
          <input
            v-model="formShift"
            type="text"
            placeholder="Shift Pagi (08:00 - 16:00)"
            class="mt-1 w-full rounded-xl border border-stone-300 px-3 py-2 text-sm text-stone-900 focus:border-stone-500 focus:outline-none"
          />
        </div>
        <div class="flex items-end pb-2">
          <label class="inline-flex items-center gap-2 text-sm text-stone-700">
            <input v-model="formActive" type="checkbox" class="rounded border-stone-300" />
            <span>{{ locale === 'en' ? 'Account Active' : 'Akun Aktif' }}</span>
          </label>
        </div>
      </div>

      <div class="flex flex-wrap items-center justify-between gap-3">
        <p v-if="feedbackMessage" class="text-xs font-medium text-emerald-700">{{ feedbackMessage }}</p>
        <span v-else class="text-xs text-stone-400">ID: Oultra29</span>
        <div class="flex flex-wrap items-center gap-2">
          <button
            v-if="editingId"
            type="button"
            class="rounded-xl border border-stone-300 bg-white px-4 py-2 text-sm font-medium text-stone-700 transition hover:bg-stone-50"
            @click="resetForm"
          >
            {{ locale === 'en' ? 'Cancel' : 'Batal' }}
          </button>
          <button
            type="submit"
            class="rounded-xl bg-[#1E1713] px-4 py-2 text-sm font-semibold text-white transition hover:bg-[#2E231D]"
          >
            {{
              editingId
                ? (locale === 'en' ? 'Save Changes' : 'Simpan Perubahan')
                : (locale === 'en' ? 'Create Account' : 'Buat Akun')
            }}
          </button>
        </div>
      </div>
    </form>

    <!-- Daftar Nama Staf, Absensi & Aksi Akun -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs space-y-4">
      <div class="flex flex-wrap items-center justify-between gap-3 border-b border-stone-100 pb-3.5">
        <div class="flex flex-wrap items-center gap-1.5 text-xs">
          <button
            v-for="r in (['ALL', 'WAITER', 'CASHIER', 'KITCHEN', 'BAR'] as const)"
            :key="r"
            type="button"
            class="rounded-lg border px-2.5 py-1 font-medium transition"
            :class="roleFilter === r ? 'border-[#1E1713] bg-[#1E1713] text-white' : 'border-stone-200 bg-stone-50 text-stone-600 hover:bg-stone-100'"
            @click="roleFilter = r"
          >
            {{ r === 'ALL' ? (locale === 'en' ? 'All Roles' : 'Semua Peran') : r }}
          </button>
        </div>
        <input
          v-model="searchQuery"
          type="text"
          :placeholder="locale === 'en' ? 'Search staff, username, zone...' : 'Cari nama, username, zona...'"
          class="w-full rounded-xl border border-stone-300 px-3 py-1.5 text-sm text-stone-900 sm:w-64 focus:border-stone-500 focus:outline-none"
        />
      </div>

      <div class="overflow-x-auto">
        <table class="w-full text-left text-sm">
          <thead>
            <tr class="border-b border-stone-100 text-[11px] uppercase tracking-wider text-stone-400">
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Staff' : 'Nama Staf' }}</th>
              <th class="py-2 pr-3 font-semibold">Username</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Role & Zone' : 'Peran & Zona' }}</th>
              <th class="py-2 pr-3 font-semibold">Shift</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Attendance' : 'Absensi' }}</th>
              <th class="py-2 pr-3 font-semibold">{{ locale === 'en' ? 'Account' : 'Akun' }}</th>
              <th v-if="isOwner" class="py-2 text-right font-semibold">{{ locale === 'en' ? 'Actions' : 'Aksi' }}</th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr v-for="item in filteredAccounts" :key="item.id">
              <td class="py-3 pr-3 font-medium text-stone-900">{{ item.name }}</td>
              <td class="py-3 pr-3 font-mono text-xs text-stone-500">{{ item.username }}</td>
              <td class="py-3 pr-3 text-xs text-stone-700">
                <span class="font-semibold">{{ item.role }}</span> · {{ item.zoneOrStation }}
              </td>
              <td class="py-3 pr-3 text-xs text-stone-600">{{ item.shiftLabel }}</td>
              <td class="py-3 pr-3 text-xs">
                <div class="flex flex-wrap items-center gap-1.5">
                  <select
                    :value="item.attendance"
                    :disabled="!isOwner"
                    class="rounded-lg border border-stone-200 bg-white px-2 py-1 text-xs font-medium text-stone-800 disabled:opacity-60"
                    @change="setAttendance(item.id, ($event.target as HTMLSelectElement).value as AttendanceStatus)"
                  >
                    <option value="PRESENT">{{ attendanceLabel('PRESENT') }}</option>
                    <option value="LATE">{{ attendanceLabel('LATE') }}</option>
                    <option value="LEAVE">{{ attendanceLabel('LEAVE') }}</option>
                    <option value="OFF">{{ attendanceLabel('OFF') }}</option>
                  </select>
                  <span class="font-mono text-[11px] text-stone-400">{{ item.checkInTime }}</span>
                </div>
              </td>
              <td class="py-3 pr-3 text-xs">
                <span
                  class="rounded-full px-2 py-0.5 font-medium"
                  :class="item.active ? 'bg-emerald-50 text-emerald-700' : 'bg-stone-100 text-stone-500'"
                >
                  {{ item.active ? (locale === 'en' ? 'Active' : 'Aktif') : (locale === 'en' ? 'Inactive' : 'Nonaktif') }}
                </span>
              </td>
              <td v-if="isOwner" class="py-3 text-right text-xs">
                <div class="inline-flex items-center gap-1.5">
                  <button
                    type="button"
                    class="rounded-lg border border-stone-300 bg-white px-2.5 py-1 font-medium text-stone-700 transition hover:bg-stone-50"
                    @click="startEditAccount(item)"
                  >
                    {{ locale === 'en' ? 'Edit' : 'Ubah' }}
                  </button>
                  <button
                    type="button"
                    class="rounded-lg border border-rose-200 bg-rose-50 px-2.5 py-1 font-medium text-rose-700 transition hover:bg-rose-100"
                    @click="deleteAccount(item)"
                  >
                    {{ locale === 'en' ? 'Delete' : 'Hapus' }}
                  </button>
                </div>
              </td>
            </tr>
            <tr v-if="filteredAccounts.length === 0">
              <td :colspan="isOwner ? 7 : 6" class="py-6 text-center text-sm text-stone-400">
                {{ locale === 'en' ? 'No staff accounts match the filter.' : 'Tidak ada akun staf yang cocok dengan filter.' }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </section>
</template>