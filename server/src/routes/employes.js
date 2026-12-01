'use strict';
const express = require('express');
const bcrypt = require('bcryptjs');
const crypto = require('crypto');
const { pool, withTransaction } = require('../db');
const { requireRole } = require('../middleware/auth');
const { notFound, forbidden, conflict, wrap, validate, uuid, dateStr, timeStr, phone, z } = require('../lib/http');
const { toMinutes } = require('../lib/scheduling');

const router = express.Router();
const admin = requireRole('admin');

const baseFields = {
  nom: z.string().trim().min(1).max(100),
  prenom: z.string().trim().min(1).max(100),
  telephone: phone,
  email: z.string().trim().toLowerCase().email().max(180),
  etat: z.enum(['Actif', 'En congé', 'Absent']).default('Actif'),
  type: z.string().trim().min(2).max(30).default("Agent d'entretien"),
  idServ: uuid,
};

const SELECT = `
  SELECT e.IdEmp id, e.NomEmp nom, e.PrenEmp prenom, e.TelEmp telephone, e.EmailEmp email,
         e.EtatEmp etat, e.TypeEmp type, e.IdServ idServ, s.LibelServ service,
         c.IdCollect idCollect, c.NomCollect collection, c.CouleurCollect couleur, cu.StatutCmptUtil compteStatut
  FROM EMPLOYE e
  JOIN SERVICE s ON s.IdServ = e.IdServ
  JOIN COLLECTION c ON c.IdCollect = s.IdCollect
  JOIN COMPTE_UTILISATEUR cu ON cu.IdCmptUtil = e.IdCmptUtil`;

/** Un employé ne peut agir que sur sa propre fiche ; l'administration sur toutes. */
function selfOrAdmin(req, _res, next) {
  if (req.user.role === 'admin' || (req.user.role === 'employe' && req.user.employeId === req.params.id)) return next();
  next(forbidden());
}

router.get('/moi', requireRole('employe'), wrap(async (req, res) => {
  const [rows] = await pool.query(`${SELECT} WHERE e.IdEmp = ?`, [req.user.employeId]);
  if (!rows[0]) throw notFound('Employé');
  res.json(rows[0]);
}));

router.get('/', admin, wrap(async (_req, res) => {
  const [rows] = await pool.query(`${SELECT} ORDER BY e.NomEmp, e.PrenEmp`);
  res.json(rows);
}));

router.get('/:id', admin, wrap(async (req, res) => {
  const [rows] = await pool.query(`${SELECT} WHERE e.IdEmp = ?`, [req.params.id]);
  if (!rows[0]) throw notFound('Employé');
  res.json(rows[0]);
}));

router.post('/', admin,
  validate(z.object({ ...baseFields, motDePasse: z.string().min(8, '8 caractères minimum').max(200) })),
  wrap(async (req, res) => {
    const v = req.valid;
    const hash = await bcrypt.hash(v.motDePasse, 12);
    const idCmpt = crypto.randomUUID(); const id = crypto.randomUUID();
    await withTransaction(async (conn) => {
      const [[role]] = await conn.query('SELECT IdRole FROM ROLE WHERE LibelRole = ?', ['Employé']);
      await conn.query(
        'INSERT INTO COMPTE_UTILISATEUR (IdCmptUtil, EmailCmptUtil, MdpCmptUtil, IdRole) VALUES (?,?,?,?)',
        [idCmpt, v.email, hash, role.IdRole]);
      await conn.query(
        `INSERT INTO EMPLOYE (IdEmp, NomEmp, PrenEmp, TelEmp, EmailEmp, EtatEmp, TypeEmp, IdCmptUtil, IdServ)
         VALUES (?,?,?,?,?,?,?,?,?)`,
        [id, v.nom, v.prenom, v.telephone, v.email, v.etat, v.type, idCmpt, v.idServ]);
    });
    res.status(201).json({ id });
  }));

router.put('/:id', admin, validate(z.object({ ...baseFields, compteActif: z.boolean().default(true) })),
  wrap(async (req, res) => {
    const v = req.valid;
    await withTransaction(async (conn) => {
      const [rows] = await conn.query('SELECT IdCmptUtil FROM EMPLOYE WHERE IdEmp = ? FOR UPDATE', [req.params.id]);
      if (!rows[0]) throw notFound('Employé');
      await conn.query(
        `UPDATE EMPLOYE SET NomEmp=?, PrenEmp=?, TelEmp=?, EmailEmp=?, EtatEmp=?, TypeEmp=?, IdServ=? WHERE IdEmp=?`,
        [v.nom, v.prenom, v.telephone, v.email, v.etat, v.type, v.idServ, req.params.id]);
      await conn.query(
        'UPDATE COMPTE_UTILISATEUR SET EmailCmptUtil=?, StatutCmptUtil=? WHERE IdCmptUtil=?',
        [v.email, v.compteActif ? 'Actif' : 'Inactif', rows[0].IdCmptUtil]);
    });
    res.json({ ok: true });
  }));

// ── Disponibilités (déclarées par l'employé, modifiables par l'administration) ──
const dispoMap = `SELECT IdDispo id, DATE_FORMAT(JourDispo,'%Y-%m-%d') jour,
  TIME_FORMAT(HeureDebDispo,'%H:%i') debut, TIME_FORMAT(HeureFinDispo,'%H:%i') fin`;

router.get('/:id/disponibilites', selfOrAdmin,
  validate(z.object({ from: dateStr.optional(), to: dateStr.optional() }), 'query'),
  wrap(async (req, res) => {
    const { from, to } = req.valid;
    const where = ['IdEmp = ?']; const params = [req.params.id];
    if (from) { where.push('JourDispo >= ?'); params.push(from); }
    if (to) { where.push('JourDispo <= ?'); params.push(to); }
    const [rows] = await pool.query(
      `${dispoMap} FROM DISPONIBILITE WHERE ${where.join(' AND ')} ORDER BY JourDispo, HeureDebDispo LIMIT 500`, params);
    res.json(rows);
  }));

router.post('/:id/disponibilites', selfOrAdmin,
  validate(z.object({ jour: dateStr, debut: timeStr, fin: timeStr })),
  wrap(async (req, res) => {
    const { jour, debut, fin } = req.valid;
    if (toMinutes(fin) <= toMinutes(debut)) throw conflict("L'heure de fin doit suivre l'heure de début.");
    const [emp] = await pool.query('SELECT 1 FROM EMPLOYE WHERE IdEmp = ?', [req.params.id]);
    if (!emp[0]) throw notFound('Employé');
    const id = crypto.randomUUID();
    await pool.query(
      'INSERT INTO DISPONIBILITE (IdDispo, JourDispo, HeureDebDispo, HeureFinDispo, IdEmp) VALUES (?,?,?,?,?)',
      [id, jour, debut, fin, req.params.id]);
    res.status(201).json({ id });
  }));

router.delete('/:id/disponibilites/:dispoId', selfOrAdmin, wrap(async (req, res) => {
  const [r] = await pool.query('DELETE FROM DISPONIBILITE WHERE IdDispo = ? AND IdEmp = ?', [req.params.dispoId, req.params.id]);
  if (!r.affectedRows) throw notFound('Disponibilité');
  res.status(204).end();
}));

module.exports = router;
