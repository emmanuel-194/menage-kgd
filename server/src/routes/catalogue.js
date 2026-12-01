'use strict';
const express = require('express');
const crypto = require('crypto');
const { pool } = require('../db');
const { requireRole } = require('../middleware/auth');
const { notFound, wrap, validate, uuid, z } = require('../lib/http');
const { parseGrille } = require('../lib/pricing');

const collections = express.Router();
const services = express.Router();
const admin = requireRole('admin');

const collectionBody = z.object({
  nom: z.string().trim().min(2).max(50),
  description: z.string().trim().min(1).max(255),
  couleur: z.string().regex(/^#[0-9A-Fa-f]{6}$/, 'Couleur attendue : #RRGGBB'),
  tauxHoraire: z.number().positive().max(1000),
  minimum: z.number().min(0).max(10000).default(0),
});

const serviceBody = z.object({
  libelle: z.string().trim().min(2).max(100),
  description: z.string().trim().min(1).max(255),
  type: z.enum(['Résidentiel', 'Commercial']),
  idCollect: uuid,
});

const mapCollection = (c, services = []) => ({
  id: c.IdCollect, nom: c.NomCollect, description: c.DescCollect, couleur: c.CouleurCollect,
  grille: parseGrille(c.GrilleCollect), services,
});
const mapService = (s) => ({
  id: s.IdServ, libelle: s.LibelServ, description: s.DescServ, type: s.TypeServ, idCollect: s.IdCollect,
});

// ── Collections (tous les rôles connectés peuvent consulter) ────────────────
collections.get('/', wrap(async (req, res) => {
  const [cols] = await pool.query('SELECT * FROM COLLECTION ORDER BY NomCollect');
  const [svcs] = await pool.query('SELECT * FROM SERVICE ORDER BY LibelServ');
  const out = cols.map((c) => {
    const m = mapCollection(c, svcs.filter((s) => s.IdCollect === c.IdCollect).map(mapService));
    // La grille tarifaire est une donnée interne : visible seulement par l'administration.
    if (req.user.role !== 'admin') delete m.grille;
    return m;
  });
  res.json(out);
}));

collections.post('/', admin, validate(collectionBody), wrap(async (req, res) => {
  const v = req.valid;
  const id = crypto.randomUUID();
  await pool.query(
    'INSERT INTO COLLECTION (IdCollect, NomCollect, GrilleCollect, DescCollect, CouleurCollect) VALUES (?,?,?,?,?)',
    [id, v.nom, JSON.stringify({ tauxHoraire: v.tauxHoraire, minimum: v.minimum }), v.description, v.couleur]);
  res.status(201).json({ id });
}));

collections.put('/:id', admin, validate(collectionBody), wrap(async (req, res) => {
  const v = req.valid;
  const [r] = await pool.query(
    'UPDATE COLLECTION SET NomCollect=?, GrilleCollect=?, DescCollect=?, CouleurCollect=? WHERE IdCollect=?',
    [v.nom, JSON.stringify({ tauxHoraire: v.tauxHoraire, minimum: v.minimum }), v.description, v.couleur, req.params.id]);
  if (!r.affectedRows) throw notFound('Collection');
  res.json({ ok: true });
}));

// ── Services ────────────────────────────────────────────────────────────────
services.get('/', wrap(async (_req, res) => {
  const [rows] = await pool.query('SELECT * FROM SERVICE ORDER BY LibelServ');
  res.json(rows.map(mapService));
}));

services.post('/', admin, validate(serviceBody), wrap(async (req, res) => {
  const v = req.valid;
  const id = crypto.randomUUID();
  await pool.query(
    'INSERT INTO SERVICE (IdServ, LibelServ, DescServ, TypeServ, IdCollect) VALUES (?,?,?,?,?)',
    [id, v.libelle, v.description, v.type, v.idCollect]);
  res.status(201).json({ id });
}));

services.put('/:id', admin, validate(serviceBody), wrap(async (req, res) => {
  const v = req.valid;
  const [r] = await pool.query(
    'UPDATE SERVICE SET LibelServ=?, DescServ=?, TypeServ=?, IdCollect=? WHERE IdServ=?',
    [v.libelle, v.description, v.type, v.idCollect, req.params.id]);
  if (!r.affectedRows) throw notFound('Service');
  res.json({ ok: true });
}));

services.delete('/:id', admin, wrap(async (req, res) => {
  const [r] = await pool.query('DELETE FROM SERVICE WHERE IdServ = ?', [req.params.id]); // 409 si utilisé
  if (!r.affectedRows) throw notFound('Service');
  res.status(204).end();
}));

module.exports = { collections, services };
