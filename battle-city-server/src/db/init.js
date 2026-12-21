import { initDb, pool } from './pool.js';

export { initDb };

// Allow running directly: `npm run db:init`
if (import.meta.url === `file://${process.argv[1]}`) {
  initDb()
    .then(() => {
      console.log('[db] init complete');
      return pool.end();
    })
    .catch((err) => {
      console.error('[db] init failed', err);
      process.exit(1);
    });
}
