'use strict';
const jwt = require('jsonwebtoken');
const config = require('../config');
const { HttpError } = require('../lib/http');

// Libellés de la table ROLE (voir seed) → clés utilisées par le code et par l'application.
const ROLE_KEYS = {
  'Administrateur / Direction': 'admin',
  'Employé': 'employe',
  'Client': 'client',
};

function signToken(user) {
  return jwt.sign(
    { sub: user.id, role: user.role, employeId: user.employeId || null, clientId: user.clientId || null },
    config.jwt.secret,
    { expiresIn: config.jwt.expiresIn, algorithm: 'HS256' },
  );
}

/** Vérifie le jeton (en-tête Authorization: Bearer …) et renseigne req.user. */
function authenticate(req, _res, next) {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) return next(new HttpError(401, 'Authentification requise.'));
  try {
    const p = jwt.verify(token, config.jwt.secret, { algorithms: ['HS256'] });
    req.user = { id: p.sub, role: p.role, employeId: p.employeId, clientId: p.clientId };
    next();
  } catch {
    next(new HttpError(401, 'Session expirée ou invalide.'));
  }
}

/** Contrôle d'accès par rôle : à placer après authenticate. */
const requireRole = (...roles) => (req, _res, next) => {
  if (!req.user || !roles.includes(req.user.role)) {
    return next(new HttpError(403, 'Vous n\'avez pas accès à cette fonction.'));
  }
  next();
};

module.exports = { ROLE_KEYS, signToken, authenticate, requireRole };
