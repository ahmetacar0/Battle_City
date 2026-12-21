import http from 'node:http';
import express from 'express';
import cors from 'cors';
import { config } from './config.js';
import { initDb } from './db/init.js';
import authRoutes from './auth/routes.js';
import socialRoutes from './social/routes.js';
import { GameServer } from './game/GameServer.js';

async function main() {
  await initDb();

  const app = express();
  app.use(cors());
  app.use(express.json());

  app.get('/health', (req, res) => res.json({ ok: true, ts: Date.now() }));

  app.use('/api/auth', authRoutes);
  app.use('/api/social', socialRoutes);

  // Central error handler
  app.use((err, req, res, next) => {
    console.error('[http] error', err);
    if (res.headersSent) return next(err);
    res.status(500).json({ error: 'server_error' });
  });

  const server = http.createServer(app);
  const game = new GameServer(server);

  server.listen(config.port, () => {
    console.log(`[http] REST API listening on http://localhost:${config.port}`);
    console.log(`[game] connect via ws://localhost:${config.port}/game?token=JWT`);
  });

  const shutdown = () => {
    console.log('\n[server] shutting down...');
    game.stop();
    server.close(() => process.exit(0));
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

main().catch((err) => {
  console.error('[server] fatal startup error', err);
  process.exit(1);
});
