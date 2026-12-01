'use strict';
const express = require('express');
const crypto = require('crypto');
const { pool } = require('../db');
const { requireRole } = require('../middleware/auth');
const { notFound, wrap, validate, phone, z } = require('../lib/http');

const router = express.Router();
router.use(requireRole('admin'));

const body = z.object({
  nom: z.string().trim().min(1).max(100),
  prenom: z.string().trim().min(1).max(100),
  telephone: phone,
  email: z.string().trim().toLowerCase().email().max(180).nullish().or(z.literal('')),
  adresse: z.string().trim().min(5).max(255),
  instructions: z.string().trim().max(255).nullish(),
  type: z.enum(['Résidentiel', 'Commercial']).default('Résidentiel'),
  statut: z.enum(['Actif', 'Inactif']).default('Actif'),
  notes: z.string().trim().max(255).nullish(),
});

const map = (c) => ({
  id: c.IdCli, nom: c.NomCli, prenom: c.PrenCli, telephone: c.TelCli, email: c.EmailCli,
  adresse: c.AdresCli, instructions: c.InstCli, type: c.TypeCli, statut: c.StatutCli,
  notes: c.NotesCli, aUnCompte: !!c.IdCmptUtil,
});

router.get('/', validate(z.object({
  q: z.string().trim().max(100).optional(),
  statut: z.enum(['Actif', 'Inactif']).optional(),
}), 'query'), wrap(async (req, res) => {
  const { q, statut } = req.valid;
  const where = []; const params = [];
  if (q) {
    where.push('(NomCli LIKE ? OR PrenCli LIKE ? OR TelCli LIKE ? OR EmailCli LIKE ?)');
    const like = `%${q.replace(/[%_]/g, '\\$&')}%`;
    params.push(like, like, like, like);
  }
  if (statut) { where.push('StatutCli = ?'); params.push(statut); }
  const [rows] = await pool.query(
    `SELECT * FROM CLIENT ${where.length ? 'WHERE ' + where.join(' AND ') : ''} ORDER BY NomCli, PrenCli LIMIT 500`, params);
  res.json(rows.map(map));
}));

router.get('/:id', wrap(async (req, res) => {
  const [rows] = await pool.query('SELECT * FROM CLIENT WHERE IdCli = ?', [req.params.id]);
  if (!rows[0]) throw notFound('Client');
  const [dem] = await pool.query(
    `SELECT RefDem ref, DATE_FORMAT(DateDem,'%Y-%m-%d') date, StatDem statut, FreqDem frequence
     FROM DEMANDE WHERE IdCli = ? ORDER BY DateDem DESC, RefDem DESC`, [req.params.id]);
  const [[stats]] = await pool.query(
    `SELECT COUNT(DISTINCT i.IdInter) nbInterventions, ROUND(AVG(n.NoteSatisf),1) noteMoyenne
     FROM DEMANDE d
     LEFT JOIN INTERVENTION i ON i.RefDem = d.RefDem AND i.StatInter = 'Terminée'
     LEFT JOIN NOTE n ON n.IdInter = i.IdInter AND n.TypeNote = 'Satisfaction'
     WHERE d.IdCli = ?`, [req.params.id]);
  res.json({ ...map(rows[0]), demandes: dem, nbInterventions: stats.nbInterventions, noteMoyenne: stats.noteMoyenne });
}));

router.post('/', validate(body), wrap(async (req, res) => {
  const v = req.valid; const id = crypto.randomUUID();
  await pool.query(
    `INSERT INTO CLIENT (IdCli, NomCli, PrenCli, TelCli, EmailCli, AdresCli, InstCli, TypeCli, StatutCli, NotesCli)
     VALUES (?,?,?,?,?,?,?,?,?,?)`,
    [id, v.nom, v.prenom, v.telephone, v.email || null, v.adresse, v.instructions || null, v.type, v.statut, v.notes || null]);
  res.status(201).json({ id });
}));

router.put('/:id', validate(body), wrap(async (req, res) => {
  const v = req.valid;
  const [r] = await pool.query(
    `UPDATE CLIENT SET NomCli=?, PrenCli=?, TelCli=?, EmailCli=?, AdresCli=?, InstCli=?, TypeCli=?, StatutCli=?, NotesCli=?
     WHERE IdCli=?`,
    [v.nom, v.prenom, v.telephone, v.email || null, v.adresse, v.instructions || null, v.type, v.statut, v.notes || null, req.params.id]);
  if (!r.affectedRows) throw notFound('Client');
  res.json({ ok: true });
}));

module.exports = router;
