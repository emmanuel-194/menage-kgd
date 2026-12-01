'use strict';
require('dotenv').config();

const isProd = process.env.NODE_ENV === 'production';

const config = {
  isProd,
  port: parseInt(process.env.PORT || '3000', 10),
  db: {
    host: process.env.DB_HOST || '127.0.0.1',
    port: parseInt(process.env.DB_PORT || '3306', 10),
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_NAME || 'menage_kgd',
  },
  jwt: {
    secret: process.env.JWT_SECRET || '',
    expiresIn: process.env.JWT_EXPIRES_IN || '8h',
  },
  corsOrigins: (process.env.CORS_ORIGINS || '*').split(',').map((s) => s.trim()).filter(Boolean),
};

if (config.jwt.secret.length < 32) {
  throw new Error('JWT_SECRET manquant ou trop court (32 caractères minimum). Voir .env.example.');
}
if (isProd && config.corsOrigins.includes('*')) {
  throw new Error('CORS_ORIGINS ne doit pas valoir * en production.');
}

module.exports = config;
