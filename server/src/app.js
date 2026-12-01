'use strict';
const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const config = require('./config');
const { HttpError } = require('./lib/http');
const { authenticate } = require('./middleware/auth');

const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1);

app.use(helmet());
app.use(cors({
  origin: config.corsOrigins.includes('*') ? true : config.corsOrigins,
  methods: ['GET', 'POST', 'PUT', 'DELETE'],
  allowedHeaders: ['Content-Type', 'Authorization'],
}));
app.use(express.json({ limit: '100kb' }));

app.get('/api/health', (_req, res) => res.json({ status: 'ok' }));

app.use('/api/auth', require('./routes/auth'));

// Tout le reste exige un utilisateur connecté.
app.use('/api', authenticate);
app.use('/api/collections', require('./routes/catalogue').collections);
app.use('/api/services', require('./routes/catalogue').services);
app.use('/api/clients', require('./routes/clients'));
app.use('/api/employes', require('./routes/employes'));
app.use('/api/demandes', require('./routes/demandes'));
app.use('/api/interventions', require('./routes/interventions'));
app.use('/api/dashboard', require('./routes/dashboard'));

app.use('/api', (_req, _res, next) => next(new HttpError(404, 'Route inconnue.')));

// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  if (err instanceof HttpError) {
    return res.status(err.status).json({ erreur: err.message, details: err.details });
  }
  if (err && err.type === 'entity.parse.failed') {
    return res.status(400).json({ erreur: 'Corps de requête JSON invalide.' });
  }
  if (err && err.code === 'ER_DUP_ENTRY') {
    return res.status(409).json({ erreur: 'Cette valeur existe déjà.' });
  }
  if (err && (err.code === 'ER_ROW_IS_REFERENCED_2' || err.code === 'ER_NO_REFERENCED_ROW_2')) {
    return res.status(409).json({ erreur: 'Opération impossible : des données y sont rattachées.' });
  }
  console.error(err);
  res.status(500).json({ erreur: 'Erreur interne du serveur.' });
});

module.exports = app;
