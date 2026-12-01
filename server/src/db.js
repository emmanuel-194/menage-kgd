'use strict';
const mysql = require('mysql2/promise');
const config = require('./config');

const pool = mysql.createPool({
  ...config.db,
  waitForConnections: true,
  connectionLimit: 10,
  charset: 'utf8mb4',
  dateStrings: true,       // DATE/TIME restent des chaînes (pas de décalage de fuseau)
  decimalNumbers: true,    // DECIMAL → nombre JS
  timezone: 'Z',
});

/** Exécute fn(conn) dans une transaction ; commit si OK, rollback sinon. */
async function withTransaction(fn) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const result = await fn(conn);
    await conn.commit();
    return result;
  } catch (err) {
    try { await conn.rollback(); } catch { /* connexion déjà perdue */ }
    throw err;
  } finally {
    conn.release();
  }
}

module.exports = { pool, withTransaction };
