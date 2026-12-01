'use strict';
// Crée (ou recrée) la base à partir de database/schema.sql. ATTENTION : supprime les tables existantes.
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
const config = require('../src/config');

(async () => {
  if (config.isProd && !process.argv.includes('--yes')) {
    console.error('Production : ce script supprime les tables. Relancez avec --yes si c\'est voulu.');
    process.exit(1);
  }
  const sql = fs.readFileSync(path.join(__dirname, '..', '..', 'database', 'schema.sql'), 'utf8');
  const { database, ...conn } = config.db;
  const c = await mysql.createConnection({ ...conn, multipleStatements: true, charset: 'utf8mb4' });
  try {
    await c.query(sql.replace(/menage_kgd/g, database));
    console.log(`Base « ${database} » créée : 14 tables.`);
  } finally {
    await c.end();
  }
})().catch((e) => { console.error(e.message); process.exit(1); });
