'use strict';
const { z } = require('zod');

class HttpError extends Error {
  constructor(status, message, details) {
    super(message);
    this.status = status;
    this.details = details;
  }
}

const notFound = (what = 'Ressource') => new HttpError(404, `${what} introuvable.`);
const forbidden = (msg = 'Accès refusé.') => new HttpError(403, msg);
const badRequest = (msg, details) => new HttpError(400, msg, details);
const conflict = (msg, details) => new HttpError(409, msg, details);

/** Enveloppe un handler async pour transmettre les erreurs à Express. */
const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);

/** Valide req.body / req.query avec un schéma zod ; le résultat est exposé dans req.valid. */
const validate = (schema, source = 'body') => (req, _res, next) => {
  const parsed = schema.safeParse(req[source]);
  if (!parsed.success) {
    const details = parsed.error.issues.map((i) => ({ champ: i.path.join('.'), message: i.message }));
    return next(new HttpError(422, 'Données invalides.', details));
  }
  req.valid = parsed.data;
  next();
};

// Types réutilisables
const uuid = z.string().uuid();
const dateStr = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Date attendue au format AAAA-MM-JJ');
const timeStr = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Heure attendue au format HH:MM');
const phone = z.string().trim().min(6).max(20);

module.exports = { HttpError, notFound, forbidden, badRequest, conflict, wrap, validate, uuid, dateStr, timeStr, phone, z };
