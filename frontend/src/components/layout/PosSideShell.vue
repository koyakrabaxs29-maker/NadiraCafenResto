<script setup lang="ts">
import { useI18n } from "vue-i18n";
import { i18n, setAppLocale, type SupportedLocale } from "../../i18n";
// [Oultra29] Path aset publik agar tidak gagal di-resolve saat file belum disalin
const logoSrc = `${import.meta.env.BASE_URL}logo-nadira.png`;
// [Oultra29] Shell navigasi 6 peran dengan header tinggi & side navbar putih ala referensi
import { computed, onBeforeUnmount, onMounted, ref, watch } from "vue";
import type { NavSectionId, StaffRole } from "../../types/nadira";

const props = withDefaults(
  defineProps<{
    activeRole: StaffRole;
    activeSection: NavSectionId;
    roleOptions?: StaffRole[];
    brandTitle?: string;
    brandSubtitle?: string;
    apiHealthy?: boolean;
    backupAgeLabel?: string;
    overallLevel?: string;
    seedCount?: number;
    closeoutStatus?: string;
  }>(),
  {
    roleOptions: () => [
      "OWNER",
      "WAITER",
      "BARISTA",
      "CHEF",
      "CASHIER",
      "DEVELOPER",
    ],
    brandTitle: "Nadira Cafe & Resto",
    brandSubtitle: "",
  },
);

const emit = defineEmits<{
  "update:activeRole": [role: StaffRole];
  "update:activeSection": [section: NavSectionId];
  openQuickRefund: [];
}>();
const { t, locale } = useI18n();
function onLocaleChange(event: Event): void {
  const target = event.target as HTMLSelectElement | null;
  const val = (target?.value === "en" ? "en" : "id") as SupportedLocale;
  locale.value = val;
  (i18n.global.locale as { value: SupportedLocale }).value = val;
  setAppLocale(val);
}

const drawerOpen = ref(false);

const roleMeta: Record<StaffRole, { label: string; allowed: NavSectionId[] }> =
  {
    OWNER: {
      label: "Owner",
      allowed: [
        "owner-overview",
        "owner-ledger",
        "owner-menu",
        "owner-staff",
        "reservations",
      ],
    },
    WAITER: {
      label: "Waiter",
      allowed: ["tables-floor", "pos-refund", "reservations"],
    },
    BARISTA: {
      label: "Barista",
      allowed: ["bar-queue"],
    },
    CHEF: {
      label: "Chef",
      allowed: ["kitchen-queue"],
    },
    CASHIER: {
      label: "Cashier",
      allowed: ["pos-refund", "tables-floor", "owner-ledger"],
    },
    DEVELOPER: {
      label: "Developer",
      allowed: ["dev-diagnostics", "ops-thresholds", "owner-refund-audit"],
    },
  };

const allNavItems = computed<
  Array<{ id: NavSectionId; label: string; hint?: string; badge?: string }>
>(() => [
  {
    id: "owner-overview",
    label: t("nav.home"),
    hint: "Ringkasan harian, mingguan, bulanan & tahunan",
  },
  { id: "owner-ledger", label: t("nav.ledger"), hint: t("nav.ledgerHint") },
  {
    id: "owner-menu",
    label: t("nav.menu"),
    hint: "Kelola makanan, minuman, harga & stok",
  },
  {
    id: "owner-staff",
    label: t("nav.staff"),
    hint: "Absensi, akun staf & kontrol shift",
  },
  {
    id: "reservations",
    label: t("nav.reservations"),
    hint: "Meja & Pre-Order",
  },
  {
    id: "pos-refund",
    label: "CASHIER & Refund",
    hint: "Kasir, struk & refund",
    badge: "LIVE",
  },
  {
    id: "tables-floor",
    label: "Denah 30 Meja",
    hint: "T-01 s.d. T-30, gabung & extra",
    badge: "30+",
  },
  {
    id: "kitchen-queue",
    label: "Antrean Dapur",
    hint: "Akun CHEF · area masak",
    badge: "KIT",
  },
  {
    id: "bar-queue",
    label: "Antrean BARISTA",
    hint: "Akun BARISTA · area kopi & racik",
    badge: "BAR",
  },
  {
    id: "owner-refund-audit",
    label: t("nav.refundAuditLabel"),
    hint: t("nav.refundAuditHint"),
  },
  {
    id: "ops-thresholds",
    label: t("nav.opsThresholdsLabel"),
    hint: t("nav.opsThresholdsHint"),
  },
  {
    id: "dev-diagnostics",
    label: "Diagnostik & RBAC",
    hint: "Header Fastify & status sesi",
  },
]);

// [Oultra29] Normalisasi role agar alias/case tidak membuat roleMeta kosong
const normalizedRole = computed<StaffRole>(() => {
  const upper = String(props.activeRole ?? "OWNER")
    .trim()
    .toUpperCase();
  const aliasMap: Record<string, StaffRole> = {
    BAR: "BARISTA",
    KITCHEN: "CHEF",
    KASIR: "CASHIER",
  };
  const resolved = aliasMap[upper] ?? upper;
  return (resolved in roleMeta ? resolved : "OWNER") as StaffRole;
});
const visibleNavItems = computed<
  Array<{ id: NavSectionId; label: string; hint?: string; badge?: string }>
>(() => {
  const meta = roleMeta[normalizedRole.value] ?? roleMeta.OWNER;
  const allowed = meta.allowed ?? [];
  const seen = new Set<NavSectionId>();
  const items = allNavItems.value.filter((item) => {
    if (!allowed.includes(item.id) || seen.has(item.id)) return false;
    seen.add(item.id);
    return true;
  });
  if (items.length > 0) return items;
  if (normalizedRole.value === "OWNER") {
    return [
      {
        id: "owner-overview",
        label: t("nav.home"),
        hint: "Ringkasan harian, mingguan, bulanan & tahunan",
      },
      { id: "owner-ledger", label: t("nav.ledger"), hint: t("nav.ledgerHint") },
      {
        id: "owner-menu",
        label: t("nav.menu"),
        hint: "Kelola makanan, minuman, harga & stok",
      },
      {
        id: "owner-staff",
        label: t("nav.staff"),
        hint: "Absensi, akun staf & kontrol shift",
      },
      {
        id: "reservations",
        label: t("nav.reservations"),
        hint: "Meja & Pre-Order",
      },
    ];
  }
  return allNavItems.value.slice(0, 1);
});

// [Oultra29] Helper label peran aman dengan fallback alias/case
function roleLabel(roleValue: StaffRole | string | undefined): string {
  const upper = String(roleValue ?? "OWNER")
    .trim()
    .toUpperCase();
  const aliasMap: Record<string, StaffRole> = {
    BAR: "BARISTA",
    KITCHEN: "CHEF",
    KASIR: "CASHIER",
  };
  const resolved = (aliasMap[upper] ?? upper) as StaffRole;
  return roleMeta[resolved]?.label ?? "Owner";
}
function onRoleChange(event: Event): void {
  const target = event.target as HTMLSelectElement;
  emit("update:activeRole", target.value as StaffRole);
}

// [Oultra29] Simpan & pulihkan tab aktif per peran agar tidak reset ke Home saat refresh
function sectionStorageKey(role: StaffRole): string {
  return `nadira_active_section_${role}`;
}

function readSavedSection(role: StaffRole): NavSectionId | null {
  try {
    const saved = window.localStorage.getItem(
      sectionStorageKey(role),
    ) as NavSectionId | null;
    if (!saved) return null;
    const allowed = roleMeta[role]?.allowed ?? [];
    return allowed.includes(saved) ? saved : null;
  } catch {
    return null;
  }
}

function writeSavedSection(role: StaffRole, section: NavSectionId): void {
  try {
    window.localStorage.setItem(sectionStorageKey(role), section);
  } catch {
    // Abaikan jika storage diblokir browser
  }
}
function choose(id: NavSectionId): void {
  emit("update:activeSection", id);
  writeSavedSection(normalizedRole.value, id);
  drawerOpen.value = false;
}

function onKeyDown(e: KeyboardEvent): void {
  if (e.key === "Escape" && drawerOpen.value) drawerOpen.value = false;
}

onMounted(() => {
  window.addEventListener("keydown", onKeyDown);
  const saved = readSavedSection(normalizedRole.value);
  if (saved && saved !== props.activeSection) {
    emit("update:activeSection", saved);
  }
});

watch(
  () => normalizedRole.value,
  (role) => {
    const saved = readSavedSection(role);
    if (saved && saved !== props.activeSection) {
      emit("update:activeSection", saved);
    }
  },
);
onBeforeUnmount(() => window.removeEventListener("keydown", onKeyDown));
</script>

<template>
  <header
    class="sticky top-0 z-40 h-18 w-full border-b border-white/10 bg-[#121212] text-white"
    style="
      font-family:
        &quot;Plus Jakarta Sans&quot;,
        &quot;Inter&quot;,
        system-ui,
        -apple-system,
        sans-serif;
    "
  >
    <div
      class="mx-auto flex h-full w-full max-w-360 items-center justify-between gap-4 px-4 sm:px-6"
    >
      <div class="flex min-w-0 items-center gap-4">
        <button
          type="button"
          aria-label="{{ t('nav.openMenu') }}"
          class="inline-flex h-10 w-10 shrink-0 items-center justify-center bg-transparent text-white transition hover:text-[#E5C9A8] focus:outline-none"
          @click="drawerOpen = true"
        >
          <svg
            class="h-6 w-6"
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            stroke-width="2"
          >
            <path stroke-linecap="round" d="M4 7h16M4 12h16M4 17h16" />
          </svg>
        </button>

        <button
          type="button"
          class="inline-flex min-w-0 items-center gap-2.5 bg-transparent text-left text-sm sm:text-base font-extrabold tracking-tight text-white truncate"
          @click="choose(visibleNavItems[0]?.id ?? 'owner-overview')"
        >
          <img
            :src="logoSrc"
            @error="($event.target as HTMLImageElement).style.display = 'none'"
            alt="Nadira Cafe & Resto"
            class="h-11 w-auto max-w-47.5 object-contain brightness-0 invert"
          />
        </button>

        <nav
          class="hidden items-center gap-1 lg:flex"
          aria-label="Navigasi utama"
        >
          <button
            v-for="item in visibleNavItems"
            :key="item.id"
            type="button"
            class="relative whitespace-nowrap px-2 py-2.5 text-[15px] font-semibold tracking-wide transition after:absolute after:inset-x-0 after:-bottom-px after:h-0.5 after:origin-left after:rounded-full after:bg-[#E5C9A8] after:transition-transform after:duration-200"
            :class="
              item.id === props.activeSection
                ? 'text-white after:scale-x-100'
                : 'text-neutral-300 hover:text-white after:scale-x-0'
            "
            @click="choose(item.id)"
          >
            {{ item.label }}
          </button>
        </nav>
      </div>

      <div class="hidden shrink-0 items-center gap-3 sm:flex">
        <label class="sr-only" for="role-switcher">{{
          t("nav.selectRoleAccount")
        }}</label>
        <div class="flex shrink-0 items-center gap-1.5">
          <select
            id="locale-switcher"
            :value="locale"
            :aria-label="t('shell.languageAria')"
            class="h-9 shrink-0 cursor-pointer rounded-lg border border-[#3B2E25] bg-[#1A1410] px-2.5 text-xs font-semibold text-[#F4E3CE] outline-none transition hover:border-[#C99A6B] focus:border-[#C99A6B]"
            @change="onLocaleChange"
          >
            <option value="id">ID</option>
            <option value="en">EN</option>
          </select>
        </div>
        <select
          id="role-switcher"
          :value="props.activeRole"
          class="h-10 rounded-md border border-white/20 bg-[#1E1A17] px-3.5 text-sm font-semibold text-white outline-none transition focus:border-[#C99A6B]"
          @change="onRoleChange"
        >
          <option v-for="r in props.roleOptions" :key="r" :value="r">
            {{ t("shell.accountPrefix") }}: {{ roleLabel(r) }}
          </option>
        </select>
      </div>
    </div>
  </header>

  <Teleport to="body">
    <Transition name="fade">
      <div
        v-if="drawerOpen"
        class="fixed inset-0 z-50 flex bg-black/55 backdrop-blur-[1px]"
        @click.self="drawerOpen = false"
      >
        <aside
          class="flex h-full w-82.5 max-w-[88vw] flex-col bg-white text-[#141414] shadow-2xl"
          style="
            font-family:
              &quot;Plus Jakarta Sans&quot;,
              &quot;Inter&quot;,
              system-ui,
              -apple-system,
              sans-serif;
          "
        >
          <div class="flex h-18 items-center justify-between px-5">
            <div class="flex min-w-0 items-center">
              <img
                :src="logoSrc"
                @error="
                  ($event.target as HTMLImageElement).style.display = 'none'
                "
                alt="Nadira Cafe & Resto"
                class="h-10 w-auto max-w-46.25 object-contain"
              />
            </div>
            <button
              type="button"
              aria-label="{{ t('nav.closeMenu') }}"
              class="inline-flex h-9 w-9 shrink-0 items-center justify-center bg-transparent text-[#141414] transition hover:text-[#8C5828] focus:outline-none"
              @click="drawerOpen = false"
            >
              <svg
                class="h-5 w-5"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                stroke-width="2.2"
              >
                <path stroke-linecap="round" d="M6 6l12 12M18 6L6 18" />
              </svg>
            </button>
          </div>

          <!-- Kontrol ganti akun khusus mobile di dalam side navbar -->
          <div class="border-neutral-200 px-5 py-3.5 sm:hidden">
            <label
              for="drawer-role-switcher"
              class="mb-1.5 block text-[11px] font-bold uppercase tracking-wider text-neutral-500"
            >
              {{ t("shell.accountMenuLabel") }}
            </label>
            <select
              id="drawer-role-switcher"
              :value="props.activeRole"
              class="h-10 w-full rounded-md border border-neutral-300 bg-neutral-50 px-3 text-sm font-semibold text-[#141414] outline-none focus:border-[#C99A6B]"
              @change="onRoleChange"
            >
              <option v-for="r in props.roleOptions" :key="r" :value="r">
                {{ t("shell.accountPrefix") }}:
                {{ typeof roleLabel === "function" ? roleLabel(r) : r }}
              </option>
            </select>
          </div>
          <div class="flex-1 overflow-y-auto px-5 py-4">
            <ul class="divide-y divide-neutral-100">
              <li v-for="item in visibleNavItems" :key="item.id">
                <button
                  type="button"
                  class="flex w-full items-center justify-between py-4 text-left transition"
                  :class="
                    item.id === props.activeSection
                      ? 'text-[17px] font-extrabold text-[#141414]'
                      : 'text-[16px] font-medium text-neutral-700 hover:text-[#141414]'
                  "
                  @click="choose(item.id)"
                >
                  <span>{{ item.label }}</span>
                  <span
                    v-if="item.id === props.activeSection"
                    class="h-2.5 w-2.5 rounded-full bg-[#C99A6B]"
                  />
                </button>
              </li>
            </ul>
          </div>

          <div
            class="border-t border-neutral-200 px-5 py-4 text-xs text-neutral-500"
          >
            <p class="font-semibold text-neutral-700">
              {{ props.brandSubtitle }}
            </p>
            <p class="mt-0.5">
              {{ t("shell.activeRolePrefix") }} {{ roleLabel(normalizedRole) }}
            </p>
          </div>
        </aside>
      </div>
    </Transition>
  </Teleport>
  <main class="mx-auto w-full max-w-360 px-4 py-6 sm:px-6">
    <slot />
  </main>
</template>
