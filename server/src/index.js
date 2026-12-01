'use strict';
const config = require('./config');
const app = require('./app');
const { pool } = require('./db');

const server = app.listen(config.port, () => {
  console.log(`API Ménage KGD en écoute sur le port ${config.port} (${config.isProd ? 'production' : 'développement'})`);
});

async function shutdown() {
  server.close(async () => {
    await pool.end().catch(() => {});
    process.exit(0);
  });
}
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
