// [Oultra29] Route Fastify POST /api/v1/pos/orders
import type { FastifyInstance, FastifyPluginAsync } from 'fastify';
import { PosCreateError, type PosCreateService } from './posCreate.service.js';
import type { CreateOrderItemInput, OrderType } from './posCreate.repository.js';

interface CreateOrderHeaders {
  'idempotency-key'?: string;
}

interface CreateOrderBody {
  createdBy: string;
  orderType: OrderType;
  tableIds?: string[];
  items: CreateOrderItemInput[];
  note?: string;
}

export function createPosCreateRoutes(service: PosCreateService): FastifyPluginAsync {
  const plugin: FastifyPluginAsync = async (app: FastifyInstance) => {
    app.post<{
      Headers: CreateOrderHeaders;
      Body: CreateOrderBody;
    }>(
      '/api/v1/pos/orders',
      {
        schema: {
          headers: {
            type: 'object',
            required: ['idempotency-key'],
            properties: {
              'idempotency-key': { type: 'string', minLength: 8, maxLength: 128 },
            },
          },
          body: {
            type: 'object',
            required: ['createdBy', 'orderType', 'items'],
            properties: {
              createdBy: { type: 'string', minLength: 36, maxLength: 36 },
              orderType: { type: 'string', enum: ['DINE_IN', 'TAKEAWAY', 'DELIVERY'] },
              tableIds: {
                type: 'array',
                items: { type: 'string', minLength: 36, maxLength: 36 },
              },
              items: {
                type: 'array',
                minItems: 1,
                items: {
                  type: 'object',
                  required: ['menuItemId', 'qty'],
                  properties: {
                    menuItemId: { type: 'string', minLength: 36, maxLength: 36 },
                    qty: { type: 'integer', minimum: 1 },
                    note: { type: 'string', maxLength: 240 },
                    idemLineKey: { type: 'string', maxLength: 128 },
                  },
                },
              },
              note: { type: 'string', maxLength: 500 },
            },
          },
        },
      },
      async (req, reply) => {
        const idemKey = req.headers['idempotency-key'] ?? '';

        try {
          const data = await service.createOrder({
            createdBy: req.body.createdBy,
            idempotencyKey: idemKey,
            orderType: req.body.orderType,
            tableIds: req.body.tableIds,
            items: req.body.items,
            note: req.body.note,
          });

          return reply.code(data.idempotentReplay ? 200 : 201).send({
            ok: true,
            idempotentReplay: data.idempotentReplay,
            data,
          });
        } catch (err) {
          if (err instanceof PosCreateError) {
            return reply.code(err.statusCode).send({
              ok: false,
              code: err.code,
              message: err.message,
            });
          }

          const pgErr = err as { code?: string };
          if (pgErr?.code === '55P03' || pgErr?.code === '57014') {
            return reply.code(503).send({
              ok: false,
              code: 'DB_LOCK_TIMEOUT',
              message: 'Database sedang sibuk (lock/statement timeout), silakan retry.',
            });
          }

          req.log.error({ err }, '[Oultra29] Create order gagal');
          return reply.code(500).send({
            ok: false,
            code: 'INTERNAL_CREATE_ORDER_ERROR',
            message: 'Terjadi kesalahan saat membuat order POS.',
          });
        }
      },
    );
  };

  return plugin;
}
