// [Oultra29] Service create order POS dengan idempotency PostgreSQL (multi-instance)
import { createHash } from 'node:crypto';
import type {
  CreateOrderItemInput,
  OrderType,
  PosCreateRepository,
} from './posCreate.repository.js';

export interface CreateOrderCommand {
  createdBy: string;
  idempotencyKey: string;
  orderType: OrderType;
  tableIds?: string[];
  items: CreateOrderItemInput[];
  note?: string;
}

export interface CreateOrderResult {
  idempotencyKey: string;
  orderId: string;
  orderNo: string;
  status: string;
  orderType: OrderType;
  subtotalCents: number;
  itemCount: number;
  tableCount: number;
  ticketCount: number;
  idempotentReplay: boolean;
}

export class PosCreateError extends Error {
  constructor(
    public readonly statusCode: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = 'PosCreateError';
  }
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const VALID_ORDER_TYPES = new Set<OrderType>(['DINE_IN', 'TAKEAWAY', 'DELIVERY']);
const IDEMPOTENCY_SCOPE = 'POS_CREATE_ORDER';
const NAMESPACE_DNS_LIKE = Buffer.from('6ba7b8109dad11d180b400c04fd430c8', 'hex');

function deterministicUuidFromKey(scope: string, key: string): string {
  const hash = createHash('sha1')
    .update(NAMESPACE_DNS_LIKE)
    .update(`${scope}:${key}`, 'utf8')
    .digest();
  const bytes = Buffer.from(hash.subarray(0, 16));
  bytes[6] = (bytes[6]! & 0x0f) | 0x50;
  bytes[8] = (bytes[8]! & 0x3f) | 0x80;
  const hex = bytes.toString('hex');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20, 32)}`;
}

function buildCreateRequestHash(params: {
  createdBy: string;
  orderType: OrderType;
  tableIds: string[];
  items: CreateOrderItemInput[];
  note: string | null;
}): string {
  const normalizedTables = [...params.tableIds].sort();
  const normalizedItems = params.items.map((item, idx) => ({
    menuItemId: item.menuItemId,
    qty: item.qty,
    note: (item.note ?? '').trim(),
    idemLineKey: (item.idemLineKey ?? `line-${idx + 1}`).trim(),
  }));

  const canonical = JSON.stringify({
    createdBy: params.createdBy,
    orderType: params.orderType,
    tableIds: normalizedTables,
    items: normalizedItems,
    note: params.note,
  });

  return createHash('sha256').update(canonical).digest('hex');
}

export class PosCreateService {
  constructor(private readonly repo: PosCreateRepository) {}

  async createOrder(cmd: CreateOrderCommand): Promise<CreateOrderResult> {
    const idempotencyKey = cmd.idempotencyKey.trim();
    if (idempotencyKey.length < 8 || idempotencyKey.length > 128) {
      throw new PosCreateError(
        400,
        'INVALID_IDEMPOTENCY_KEY',
        'Header Idempotency-Key harus 8-128 karakter.',
      );
    }

    if (!UUID_REGEX.test(cmd.createdBy)) {
      throw new PosCreateError(400, 'INVALID_CREATED_BY', 'createdBy harus berupa UUID valid.');
    }

    const orderType = cmd.orderType.toUpperCase() as OrderType;
    if (!VALID_ORDER_TYPES.has(orderType)) {
      throw new PosCreateError(
        400,
        'INVALID_ORDER_TYPE',
        'orderType harus salah satu dari DINE_IN, TAKEAWAY, DELIVERY.',
      );
    }

    const tableIds = Array.from(new Set((cmd.tableIds ?? []).map((t) => t.trim()).filter(Boolean)));
    for (const tableId of tableIds) {
      if (!UUID_REGEX.test(tableId)) {
        throw new PosCreateError(400, 'INVALID_TABLE_ID', `tableId tidak valid: ${tableId}`);
      }
    }

    if (orderType === 'DINE_IN' && tableIds.length === 0) {
      throw new PosCreateError(
        400,
        'TABLE_REQUIRED_FOR_DINE_IN',
        'Order DINE_IN wajib menyertakan minimal 1 tableId.',
      );
    }

    if (!Array.isArray(cmd.items) || cmd.items.length === 0) {
      throw new PosCreateError(400, 'EMPTY_ITEMS', 'Order wajib memiliki minimal 1 item.');
    }

    const normalizedItems: CreateOrderItemInput[] = cmd.items.map((item, idx) => {
      if (!UUID_REGEX.test(item.menuItemId)) {
        throw new PosCreateError(400, 'INVALID_MENU_ITEM_ID', `menuItemId tidak valid pada item ke-${idx + 1}.`);
      }
      if (!Number.isInteger(item.qty) || item.qty <= 0) {
        throw new PosCreateError(400, 'INVALID_ITEM_QTY', `qty harus bilangan bulat > 0 pada item ke-${idx + 1}.`);
      }
      return {
        menuItemId: item.menuItemId,
        qty: item.qty,
        note: item.note?.trim() || undefined,
        idemLineKey: item.idemLineKey?.trim() || `line-${idx + 1}`,
      };
    });

    const note = cmd.note?.trim() ? cmd.note.trim() : null;
    const requestHash = buildCreateRequestHash({
      createdBy: cmd.createdBy,
      orderType,
      tableIds,
      items: normalizedItems,
      note,
    });

    const placeholderTargetId = deterministicUuidFromKey(IDEMPOTENCY_SCOPE, idempotencyKey);

    const claim = await this.repo.claimIdempotencyKey<CreateOrderResult>({
      scope: IDEMPOTENCY_SCOPE,
      idempotencyKey,
      placeholderTargetId,
      requestHash,
    });

    if (claim.status === 'COMPLETED_MATCH' && claim.responseJson !== null) {
      return { ...claim.responseJson, idempotentReplay: true };
    }

    if (claim.status === 'CONFLICT') {
      throw new PosCreateError(
        409,
        'IDEMPOTENCY_KEY_CONFLICT',
        'Idempotency-Key sudah digunakan untuk payload order yang berbeda.',
      );
    }

    if (claim.status === 'IN_PROGRESS') {
      throw new PosCreateError(
        409,
        'IDEMPOTENCY_IN_PROGRESS',
        'Pembuatan order dengan Idempotency-Key ini sedang diproses, silakan retry sesaat lagi.',
      );
    }

    try {
      const row = await this.repo.executeCreateOrderTx({
        createdBy: cmd.createdBy,
        orderType,
        tableIds,
        items: normalizedItems,
        idempotencyKey,
        note: note ?? undefined,
      });

      if (!row) {
        await this.repo.releaseIdempotencyKey({ scope: IDEMPOTENCY_SCOPE, idempotencyKey });
        throw new PosCreateError(500, 'EMPTY_ORDER_RESULT', 'Transaksi create order tidak mengembalikan baris.');
      }

      const result: CreateOrderResult = {
        idempotencyKey,
        orderId: row.order_id,
        orderNo: row.order_no,
        status: row.status,
        orderType: row.order_type,
        subtotalCents: Number(row.subtotal_cents),
        itemCount: Number(row.item_count),
        tableCount: Number(row.table_count),
        ticketCount: Number(row.ticket_count),
        idempotentReplay: Boolean(row.idempotent_replayed),
      };

      await this.repo.completeIdempotencyKey({
        scope: IDEMPOTENCY_SCOPE,
        idempotencyKey,
        targetId: row.order_id,
        responseJson: result,
      });

      return result;
    } catch (err) {
      await this.repo.releaseIdempotencyKey({ scope: IDEMPOTENCY_SCOPE, idempotencyKey }).catch(() => {});
      throw err;
    }
  }
}
