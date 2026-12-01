'use strict';
const express = require('express');
const bcrypt = require('bcryptjs');
const crypto = require('crypto');
const rateLimit = require('express-rate-limit');
const { pool, withTransaction } = require('../db');
const { ROLE_KEYS, signToken, authenticate } = require('../middleware/auth');
const { HttpError, wrap, validate, phone, z } = require('../lib/http');

const router = express.Router();

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: { erreur: 'Trop de tentatives. Réessayez dans quelques minutes.' },
});

const USER_SQL = `
  SELECT cu.IdCmptUtil id, cu.EmailCmptUtil email, cu.MdpCmptUtil hash, cu.StatutCmptUtil statut,
         r.LibelRole roleLibel,
         e.IdEmp employeId, e.NomEmp eNom, e.PrenEmp ePrenom,
         c.IdCli clientId, c.NomCli cNom, c.PrenCli cPrenom
  FROM COMPTE_UTILISATEUR cu
  JOIN ROLE r ON r.IdRole = cu.IdRole
  LEFT JOIN EMPLOYE e ON e.IdCmptUtil = cu.IdCmptUtil
  LEFT JOIN CLIENT  c ON c.IdCmptUtil = cu.IdCmptUtil`;

function publicUser(row) {
  const role = ROLE_KEYS[row.roleLibel];
  const prenom = row.ePrenom || row.cPrenom || null;
  const nom = row.eNom || row.cNom || null;
  return {
    id: row.id, email: row.email, role,
    employeId: row.employeId || null, clientId: row.clientId || null,
    prenom, nom,
    nomComplet: prenom || nom ? [prenom, nom].filter(Boolean).join(' ') : row.email,
  };
}

// Hash factice : on compare toujours un mot de passe, même si le compte n'existe pas
// (évite de révéler quels courriels sont enregistrés par le temps de réponse).
const DUMMY_HASH = bcrypt.hashSync(crypto.randomBytes(16).toString('hex'), 10);

router.post('/login', limiter,
  validate(z.object({ email: z.string().trim().toLowerCase().email(), motDePasse: z.string().min(1).max(200) })),
  wrap(async (req, res) => {
    const { email, motDePasse } = req.valid;
    const [rows] = await pool.query(`${USER_SQL} WHERE cu.EmailCmptUtil = ?`, [email]);
    const row = rows[0];
    const ok = await bcrypt.compare(motDePasse, row ? row.hash : DUMMY_HASH);
    if (!row || !ok || row.statut !== 'Actif') throw new HttpError(401, 'Courriel ou mot de passe incorrect.');
    const user = publicUser(row);
    res.json({ token: signToken(user), utilisateur: user });
  }));

router.get('/me', authenticate, wrap(async (req, res) => {
  const [rows] = await pool.query(`${USER_SQL} WHERE cu.IdCmptUtil = ?`, [req.user.id]);
  if (!rows[0] || rows[0].statut !== 'Actif') throw new HttpError(401, 'Compte inactif.');
  res.json({ utilisateur: publicUser(rows[0]) });
}));

// Création de compte par un client (portail client).
router.post('/inscription', limiter,
  validate(z.object({
    email: z.string().trim().toLowerCase().email().max(180),
    motDePasse: z.string().min(8, '8 caractères minimum').max(200),
    nom: z.string().trim().min(1).max(100),
    prenom: z.string().trim().min(1).max(100),
    telephone: phone,
    adresse: z.string().trim().min(5).max(255),
    type: z.enum(['Résidentiel', 'Commercial']).default('Résidentiel'),
  })),
  wrap(async (req, res) => {
    const v = req.valid;
    const hash = await bcrypt.hash(v.motDePasse, 12);
    const idCmpt = crypto.randomUUID();
    const idCli = crypto.randomUUID();
    await withTransaction(async (conn) => {
      const [[role]] = await conn.query('SELECT IdRole FROM ROLE WHERE LibelRole = ?', ['Client']);
      await conn.query(
        'INSERT INTO COMPTE_UTILISATEUR (IdCmptUtil, EmailCmptUtil, MdpCmptUtil, IdRole) VALUES (?,?,?,?)',
        [idCmpt, v.email, hash, role.IdRole]);
      await conn.query(
        `INSERT INTO CLIENT (IdCli, NomCli, PrenCli, TelCli, EmailCli, AdresCli, TypeCli, IdCmptUtil)
         VALUES (?,?,?,?,?,?,?,?)`,
        [idCli, v.nom, v.prenom, v.telephone, v.email, v.adresse, v.type, idCmpt]);
    });
    const [rows] = await pool.query(`${USER_SQL} WHERE cu.IdCmptUtil = ?`, [idCmpt]);
    const user = publicUser(rows[0]);
    res.status(201).json({ token: signToken(user), utilisateur: user });
  }));

router.post('/mot-de-passe', authenticate,
  validate(z.object({ ancien: z.string().min(1), nouveau: z.string().min(8, '8 caractères minimum').max(200) })),
  wrap(async (req, res) => {
    const [rows] = await pool.query('SELECT MdpCmptUtil hash FROM COMPTE_UTILISATEUR WHERE IdCmptUtil = ?', [req.user.id]);
    if (!rows[0] || !(await bcrypt.compare(req.valid.ancien, rows[0].hash))) {
      throw new HttpError(400, 'Ancien mot de passe incorrect.');
    }
    const hash = await bcrypt.hash(req.valid.nouveau, 12);
    await pool.query('UPDATE COMPTE_UTILISATEUR SET MdpCmptUtil = ? WHERE IdCmptUtil = ?', [hash, req.user.id]);
    res.json({ ok: true });
  }));

module.exports = router;
