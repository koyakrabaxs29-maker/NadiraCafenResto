// [Oultra29] Server Fastify NadiraCafe - wiring pool PG & route POS
import Fastify from 'fastify';
import { Pool } from 'pg';
import { PosCreateRepository } from './modules/pos/create/posCreate.repository.js';
import { PosCreateService } from './modules/pos/create/posCreate.service.js';
import { createPosCreateRoutes } from './modules/pos/create/posCreate.route.js';
import { PosSettleRepository } from './modules/pos/settle/posSettle.repository.js';
import { PosSettleService } from './modules/pos/settle/posSettle.service.js';
import { createPosSettleRoutes } from './modules/pos/settle/posSettle.route.js';
import { registerPosRefundRoute } from './modules/pos/refund/posRefund.route.js';

const databaseUrl = process.env.DATABASE_URL;
if (!databaseUrl) {
  throw new Error('DATABASE_URL wajib diisi sebelum menjalankan server Fastify.');
}

const app = Fastify({ logger: true });
const pool = new Pool({
  connectionString: databaseUrl,
  max: 20,
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 5_000,
});

const createService = new PosCreateService(new PosCreateRepository(pool));
const settleService = new PosSettleService(new PosSettleRepository(pool));

await app.register(createPosCreateRoutes(createService));
await app.register(createPosSettleRoutes(settleService));

app.addHook('onClose', async () => {
  await pool.end();
});

const port = Number(process.env.PORT ?? 3000);
const host = process.env.HOST ?? '0.0.0.0';
  registerPosRefundRoute(app, pool);

await app.listen({ port, host });
