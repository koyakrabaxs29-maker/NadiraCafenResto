<!-- [Oultra29] Laporan Keuangan & Pembukuan Kas - Editorial View -->
<script setup lang="ts">
import { useI18n } from "vue-i18n";
import {
  formatDomainCategory,
  formatDomainChannel,
  formatSeedDescription,
} from "../../../i18n/domainFormatters";
const { t, locale } = useI18n();
import { computed, ref } from "vue";

export interface LedgerEntryItem {
  id: string;
  date: string;
  time: string;
  type: "IN" | "OUT";
  category: string;
  channel: string;
  description: string;
  amount: number;
  actor?: string;
}

const props = withDefaults(
  defineProps<{
    role?: string;
    entries?: LedgerEntryItem[];
  }>(),
  {
    role: "OWNER",
    entries: () => [
      {
        id: "LD-101",
        date: "2026-12-20",
        time: "15:42",
        type: "IN",
        category: "Penjualan POS",
        channel: "QRIS",
        description: "Meja T-04 · Dine-in",
        amount: 345000,
        actor: "Bima",
      },
      {
        id: "LD-102",
        date: "2026-12-20",
        time: "14:18",
        type: "OUT",
        category: "Belanja Bahan",
        channel: "Transfer",
        description: "Biji kopi house blend & susu",
        amount: 680000,
        actor: "Owner",
      },
      {
        id: "LD-103",
        date: "2026-12-20",
        time: "13:05",
        type: "IN",
        category: "Penjualan POS",
        channel: "Tunai",
        description: "Meja T-11 · Resto & Pastry",
        amount: 590000,
        actor: "Bima",
      },
      {
        id: "LD-104",
        date: "2026-12-20",
        time: "11:50",
        type: "OUT",
        category: "Operasional",
        channel: "Kas Kecil",
        description: "Kemasan take-away & gas dapur",
        amount: 410000,
        actor: "Sari",
      },
      {
        id: "LD-105",
        date: "2026-12-20",
        time: "10:20",
        type: "OUT",
        category: "Refund / Retur",
        channel: "POS Refund",
        description: "Koreksi item pesanan #ORD-108",
        amount: 135000,
        actor: "Bima",
      },
      {
        id: "LD-106",
        date: "2026-12-20",
        time: "09:15",
        type: "IN",
        category: "Penjualan POS",
        channel: "EDC",
        description: "Meja T-02 · Sarapan & Kopi",
        amount: 420000,
        actor: "Bima",
      },
    ],
  },
);

const emit = defineEmits<{
  (e: "add-entry", entry: LedgerEntryItem): void;
}>();

const normalizedRole = computed(() => (props.role || "OWNER").toUpperCase());
const isOwner = computed(() => normalizedRole.value === "OWNER");
const pageEyebrow = computed(() =>
  isOwner.value
    ? "Nadira Cafe & Resto · Owner"
    : "Nadira Cafe & Resto · Shift Kasir",
);
const pageTitle = computed(() =>
  isOwner.value ? t("ledger.titleOwner") : t("ledger.titleCashier"),
);
const canExportCsv = computed(() => isOwner.value);
const canManualEntry = computed(
  () => isOwner.value || normalizedRole.value === "CASHIER",
);

const localEntries = ref<LedgerEntryItem[]>([]);
const typeFilter = ref<"ALL" | "IN" | "OUT">("ALL");
const channelFilter = ref<string>("ALL");
const searchQuery = ref<string>("");

const draftType = ref<"IN" | "OUT">("IN");
const draftCategory = ref<string>("Penjualan POS");
const draftChannel = ref<string>("QRIS");
const draftAmount = ref<number>(0);
const draftDescription = ref<string>("");

const allEntries = computed<LedgerEntryItem[]>(() => [
  ...localEntries.value,
  ...props.entries,
]);

const channels = computed<string[]>(() => {
  const set = new Set<string>(allEntries.value.map((e) => e.channel));
  return ["ALL", ...Array.from(set)];
});

const totalIn = computed(() =>
  allEntries.value
    .filter((e) => e.type === "IN")
    .reduce((sum, e) => sum + e.amount, 0),
);

const totalOut = computed(() =>
  allEntries.value
    .filter((e) => e.type === "OUT")
    .reduce((sum, e) => sum + e.amount, 0),
);

const netBalance = computed(() => totalIn.value - totalOut.value);

const expenseRatio = computed(() => {
  if (totalIn.value <= 0) return 0;
  return Math.min(100, Math.round((totalOut.value / totalIn.value) * 100));
});

const filteredEntries = computed(() => {
  const q = searchQuery.value.trim().toLowerCase();
  return allEntries.value.filter((item) => {
    if (typeFilter.value !== "ALL" && item.type !== typeFilter.value)
      return false;
    if (channelFilter.value !== "ALL" && item.channel !== channelFilter.value)
      return false;
    if (!q) return true;
    return (
      item.category.toLowerCase().includes(q) ||
      item.description.toLowerCase().includes(q) ||
      item.channel.toLowerCase().includes(q) ||
      item.id.toLowerCase().includes(q)
    );
  });
});

function formatIdr(value: number): string {
  return new Intl.NumberFormat("id-ID", {
    style: "currency",
    currency: "IDR",
    maximumFractionDigits: 0,
  }).format(value);
}

function submitEntry(): void {
  const amount = Number(draftAmount.value);
  if (!Number.isFinite(amount) || amount <= 0) return;

  const now = new Date();
  const pad = (n: number) => String(n).padStart(2, "0");
  const newItem: LedgerEntryItem = {
    id: `LD-${now.getTime().toString().slice(-5)}`,
    date: `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`,
    time: `${pad(now.getHours())}:${pad(now.getMinutes())}`,
    type: draftType.value,
    category:
      draftCategory.value.trim() ||
      (draftType.value === "IN"
        ? t("ledger.defaultCashIn")
        : t("ledger.defaultCashOut")),
    channel: draftChannel.value.trim() || t("ledger.defaultChannel"),
    description: draftDescription.value.trim() || t("ledger.defaultManualNote"),
    amount,
    actor: props.role || "OWNER",
  };

  localEntries.value = [newItem, ...localEntries.value];
  emit("add-entry", newItem);
  draftAmount.value = 0;
  draftDescription.value = "";
}

function exportCsv(): void {
  const header = t("ledger.csvHeader").split(",");
  const rows = filteredEntries.value.map((r) => [
    r.id,
    r.date,
    r.time,
    r.type === "IN" ? t("ledger.csvIn") : t("ledger.csvOut"),
    r.category,
    r.channel,
    r.description,
    String(r.amount),
    r.actor ?? "",
  ]);

  const escape = (v: string) => `"${v.replace(/"/g, '""')}"`;
  const csv = [header, ...rows]
    .map((row) => row.map(escape).join(";"))
    .join("\r\n");
  const blob = new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = `laporan-keuangan-nadira-${new Date().toISOString().slice(0, 10)}.csv`;
  link.click();
  URL.revokeObjectURL(url);
}
</script>

<template>
  <section class="space-y-6">
    <!-- Banner Editorial -->
    <div
      class="relative overflow-hidden rounded-2xl border border-[#2C221B] bg-linear-to-r from-[#14100D] via-[#1E1713] to-[#2B2019] px-6 py-6 text-white shadow-sm"
    >
      <div
        class="pointer-events-none absolute -right-12 -top-12 h-40 w-40 rounded-full bg-[#C99A6B]/15 blur-2xl"
      />
      <div
        class="relative flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between sm:gap-4"
      >
        <div class="flex flex-col gap-2">
          <p
            class="text-[11px] font-semibold uppercase tracking-[0.2em] text-[#E5C9A8]"
          >
            {{ pageEyebrow }}
          </p>
          <h2
            class="text-2xl font-semibold tracking-tight text-white sm:text-[28px]"
          >
            {{ pageTitle }}
          </h2>
          <div class="mt-1 h-0.5 w-16 rounded-full bg-[#C99A6B]" />
        </div>

        <button
          v-if="canExportCsv"
          type="button"
          class="self-start rounded-lg border border-[#C99A6B]/50 bg-[#C99A6B]/15 px-3.5 py-2 text-xs font-semibold text-[#F4E3CE] transition hover:bg-[#C99A6B]/25 sm:self-center"
          @click="exportCsv"
        >
          {{ t("ledger.exportCsv") }}
        </button>
      </div>
    </div>

    <!-- KPI Ringkasan -->
    <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div
        class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs"
      >
        <p class="text-xs font-medium text-stone-500">
          {{ t("ledger.cashIn") }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-emerald-800">
          {{ formatIdr(totalIn) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">{{ t("ledger.cashInHint") }}</p>
      </div>

      <div
        class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs"
      >
        <p class="text-xs font-medium text-stone-500">
          {{ t("ledger.cashOut") }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-rose-800">
          {{ formatIdr(totalOut) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">{{ t("ledger.cashOutHint") }}</p>
      </div>

      <div
        class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs"
      >
        <p class="text-xs font-medium text-stone-500">
          {{ t("ledger.netBalance") }}
        </p>
        <p
          class="mt-2 text-2xl font-semibold tabular-nums"
          :class="netBalance >= 0 ? 'text-stone-900' : 'text-rose-800'"
        >
          {{ netBalance >= 0 ? "+" : "" }}{{ formatIdr(netBalance) }}
        </p>
        <p class="mt-2 text-xs text-stone-500">{{ t("ledger.netHint") }}</p>
      </div>

      <div
        class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs"
      >
        <p class="text-xs font-medium text-stone-500">
          {{ t("ledger.expenseRatio") }}
        </p>
        <p class="mt-2 text-2xl font-semibold tabular-nums text-stone-900">
          {{ expenseRatio }}%
        </p>
        <div
          class="mt-2.5 h-1.5 w-full overflow-hidden rounded-full bg-stone-100"
        >
          <div
            class="h-full rounded-full bg-[#8C5828]"
            :style="{ width: `${expenseRatio}%` }"
          />
        </div>
      </div>
    </div>

    <!-- Form Catat Kas Cepat -->
    <form
      v-if="canManualEntry"
      class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs"
      @submit.prevent="submitEntry"
    >
      <div class="mb-3 flex flex-wrap items-center justify-between gap-2">
        <div>
          <h3 class="text-sm font-semibold text-stone-900">
            {{ t("ledger.manualTitle") }}
          </h3>
          <p class="text-xs text-stone-500">{{ t("ledger.manualSub") }}</p>
        </div>
      </div>

      <div class="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-6">
        <select
          v-model="draftType"
          class="h-10 rounded-lg border border-stone-300 bg-stone-50 px-3 text-xs font-semibold text-stone-900 outline-none focus:border-[#8C5828]"
        >
          <option value="IN">{{ t("ledger.cashIn") }}</option>
          <option value="OUT">{{ t("ledger.cashOut") }}</option>
        </select>

        <input
          v-model="draftCategory"
          type="text"
          :placeholder="t('ledger.categoryPlaceholder')"
          class="h-10 rounded-lg border border-stone-300 bg-white px-3 text-xs text-stone-900 outline-none focus:border-[#8C5828]"
        />

        <input
          v-model="draftChannel"
          type="text"
          :placeholder="t('ledger.channelPlaceholder')"
          class="h-10 rounded-lg border border-stone-300 bg-white px-3 text-xs text-stone-900 outline-none focus:border-[#8C5828]"
        />

        <input
          v-model.number="draftAmount"
          type="number"
          min="1"
          step="1000"
          :placeholder="t('ledger.amountPlaceholder')"
          class="h-10 rounded-lg border border-stone-300 bg-white px-3 text-xs tabular-nums text-stone-900 outline-none focus:border-[#8C5828]"
        />

        <input
          v-model="draftDescription"
          type="text"
          :placeholder="t('ledger.shortNotePlaceholder')"
          class="h-10 rounded-lg border border-stone-300 bg-white px-3 text-xs text-stone-900 outline-none focus:border-[#8C5828]"
        />

        <button
          type="submit"
          class="h-10 rounded-lg bg-[#1E1713] px-4 text-xs font-semibold text-white transition hover:bg-[#332720]"
        >
          {{ t("ledger.saveNote") }}
        </button>
      </div>
    </form>

    <!-- Filter & Tabel Buku Kas -->
    <div class="rounded-2xl border border-stone-200/90 bg-white p-5 shadow-xs">
      <div
        class="flex flex-wrap items-center justify-between gap-3 border-b border-stone-100 pb-4"
      >
        <div class="flex flex-wrap items-center gap-2">
          <div
            class="inline-flex rounded-lg border border-stone-200 bg-stone-50 p-0.5 text-xs"
          >
            <button
              type="button"
              class="rounded-md px-3 py-1 font-medium transition"
              :class="
                typeFilter === 'ALL'
                  ? 'bg-white text-stone-900 shadow-2xs'
                  : 'text-stone-500 hover:text-stone-900'
              "
              @click="typeFilter = 'ALL'"
            >
              {{ t("overview.filterAll") }}
            </button>
            <button
              type="button"
              class="rounded-md px-3 py-1 font-medium transition"
              :class="
                typeFilter === 'IN'
                  ? 'bg-white text-emerald-800 shadow-2xs'
                  : 'text-stone-500 hover:text-emerald-800'
              "
              @click="typeFilter = 'IN'"
            >
              {{ t("overview.filterIn") }}
            </button>
            <button
              type="button"
              class="rounded-md px-3 py-1 font-medium transition"
              :class="
                typeFilter === 'OUT'
                  ? 'bg-white text-rose-800 shadow-2xs'
                  : 'text-stone-500 hover:text-rose-800'
              "
              @click="typeFilter = 'OUT'"
            >
              {{ t("overview.filterOut") }}
            </button>
          </div>

          <select
            v-model="channelFilter"
            class="h-8 rounded-lg border border-stone-200 bg-white px-2.5 text-xs text-stone-700 outline-none focus:border-[#8C5828]"
          >
            <option v-for="ch in channels" :key="ch" :value="ch">
              {{ ch === "ALL" ? t("ledger.allChannels") : ch }}
            </option>
          </select>
        </div>

        <input
          v-model="searchQuery"
          type="text"
          :placeholder="t('ledger.searchPlaceholder')"
          class="h-8 w-full rounded-lg border border-stone-200 bg-stone-50 px-3 text-xs text-stone-800 outline-none focus:border-[#8C5828] sm:w-64"
        />
      </div>

      <div class="mt-3 overflow-x-auto">
        <table class="w-full text-left text-xs">
          <thead>
            <tr
              class="border-b border-stone-100 text-[11px] uppercase tracking-wider text-stone-400"
            >
              <th class="py-2.5 pr-3 font-semibold">ID</th>
              <th class="py-2.5 pr-3 font-semibold">
                {{ t("ledger.colTime") }}
              </th>
              <th class="py-2.5 pr-3 font-semibold">
                {{ t("ledger.colCategory") }}
              </th>
              <th class="py-2.5 pr-3 font-semibold">
                {{ t("ledger.colDescription") }}
              </th>
              <th class="py-2.5 pr-3 font-semibold">
                {{ t("ledger.colChannel") }}
              </th>
              <th class="py-2.5 pr-3 font-semibold">
                {{ t("ledger.colActor") }}
              </th>
              <th class="py-2.5 text-right font-semibold">
                {{ t("ledger.colAmount") }}
              </th>
            </tr>
          </thead>
          <tbody class="divide-y divide-stone-100">
            <tr
              v-for="item in filteredEntries"
              :key="item.id"
              class="text-stone-700"
            >
              <td class="py-2.5 pr-3 font-mono text-stone-500">
                {{ item.id }}
              </td>
              <td class="py-2.5 pr-3 font-mono tabular-nums text-stone-500">
                {{ item.date }} {{ item.time }}
              </td>
              <td class="py-2.5 pr-3 font-medium text-stone-900">
                {{ formatDomainCategory(item.category, locale) }}
              </td>
              <td class="py-2.5 pr-3">
                {{ formatSeedDescription(item.description, locale) }}
              </td>
              <td class="py-2.5 pr-3 text-stone-500">
                {{ formatDomainChannel(item.channel, locale) }}
              </td>
              <td class="py-2.5 pr-3 text-stone-500">
                {{ item.actor || "-" }}
              </td>
              <td
                class="py-2.5 text-right font-semibold tabular-nums"
                :class="
                  item.type === 'IN' ? 'text-emerald-700' : 'text-rose-700'
                "
              >
                {{ item.type === "IN" ? "+" : "-" }}{{ formatIdr(item.amount) }}
              </td>
            </tr>
            <tr v-if="filteredEntries.length === 0">
              <td colspan="7" class="py-8 text-center text-stone-400">
                {{ t("ledger.emptyFilter") }}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </section>
</template>
