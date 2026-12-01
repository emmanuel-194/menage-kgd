'use strict';
const express = require('express');
const crypto = require('crypto');
const { pool, withTransaction } = require('../db');
const { requireRole } = require('../middleware/auth');
const { notFound, conflict, badRequest, wrap, validate, uuid, z } = require('../lib/http');
const wf = require('../lib/workflow');
const { estimate, parseGrille, ETATS, COMPLEXITES } = require('../lib/pricing');
const { todayISO } = require('../lib/time');

const router = express.Router();
const admin = requireRole('admin');
router.use(requireRole('admin', 'client'));   // l'employé n'a aucun accès aux demandes

// Les montants affichés sont ceux de la dernière estimation (DateEstim la plus récente).
const LIST_SQL = `
  SELECT d.RefDem ref, DATE_FORMAT(d.DateDem,'%Y-%m-%d') date, d.FreqDem frequence, d.StatDem statut,
         d.DescDem description, d.MotifRejet motifRejet,
         c.IdCollect collectionId, c.NomCollect collection, c.CouleurCollect couleur,
         cl.IdCli clientId, cl.NomCli clientNom, cl.PrenCli clientPrenom, cl.TelCli clientTelephone,
         cl.AdresCli clientAdresse, cl.TypeCli clientType,
         (SELECT e.MontantEstime FROM ESTIMATION e WHERE e.RefDem = d.RefDem ORDER BY e.DateEstim DESC LIMIT 1) montantEstime,
         (SELECT e.MontantFinal  FROM ESTIMATION e WHERE e.RefDem = d.RefDem AND e.MontantFinal IS NOT NULL
            ORDER BY e.DateEstim DESC LIMIT 1) montantFinal,
         (SELECT COUNT(*) FROM INTERVENTION i WHERE i.RefDem = d.RefDem AND i.StatInter <> 'Annulée') nbInterventions
  FROM DEMANDE d
  JOIN CLIENT cl ON cl.IdCli = d.IdCli
  LEFT JOIN COLLECTION c ON c.IdCollect = d.IdCollect`;

/** Version exposable : le client ne voit jamais l'estimation préliminaire, seulement le tarif proposé. */
function shape(row, user) {
  const out = { ...row };
  if (user.role === 'client') {
    delete out.montantEstime;
    if (!['Proposée', 'Acceptée', 'Refusée'].includes(out.statut)) out.montantFinal = null;
  }
  return out;
}

async function loadDemande(ref, user, conn = pool) {
  const [rows] = await conn.query(`${LIST_SQL} WHERE d.RefDem = ?`, [ref]);
  const row = rows[0];
  // Un client qui demande la fiche d'un autre reçoit « introuvable » (on ne confirme pas l'existence).
  if (!row || (user.role === 'client' && row.clientId !== user.clientId)) throw notFound('Demande');
  return row;
}

router.get('/', validate(z.object({
  statut: z.enum(['Reçue', 'Rejetée', 'Proposée', 'Acceptée', 'Refusée']).optional(),
  q: z.string().trim().max(100).optional(),
  idCli: uuid.optional(),
}), 'query'), wrap(async (req, res) => {
  const { statut, q, idCli } = req.valid;
  const where = []; const params = [];
  if (req.user.role === 'client') { where.push('d.IdCli = ?'); params.push(req.user.clientId); }
  else if (idCli) { where.push('d.IdCli = ?'); params.push(idCli); }
  if (statut) { where.push('d.StatDem = ?'); params.push(statut); }
  if (q) {
    const like = `%${q.replace(/[%_]/g, '\\$&')}%`;
    where.push('(d.RefDem LIKE ? OR cl.NomCli LIKE ? OR cl.PrenCli LIKE ?)');
    params.push(like, like, like);
  }
  const [rows] = await pool.query(
    `${LIST_SQL} ${where.length ? 'WHERE ' + where.join(' AND ') : ''} ORDER BY d.DateDem DESC, d.RefDem DESC LIMIT 300`, params);
  res.json(rows.map((r) => shape(r, req.user)));
}));

router.get('/:ref', wrap(async (req, res) => {
  const row = await loadDemande(req.params.ref, req.user);
  const out = shape(row, req.user);
  if (req.user.role === 'admin') {
    const [est] = await pool.query(
      `SELECT IdEstim id, TypePropriete typePropriete, Superficie superficie, NbPieces nbPieces, NbSallesBain nbSallesBain,
              EtatGeneral etatGeneral, BesoinsPart besoinsPart, ComplexServ complexite,
              MontantEstime montantEstime, MontantFinal montantFinal
       FROM ESTIMATION WHERE RefDem = ? ORDER BY DateEstim DESC`, [req.params.ref]);
    out.estimations = est;
  }
  const [inter] = await pool.query(
    `SELECT IdInter id, DATE_FORMAT(DateInter,'%Y-%m-%d') date, TIME_FORMAT(HeurInter,'%H:%i') heure, StatInter statut
     FROM INTERVENTION WHERE RefDem = ? ORDER BY DateInter, HeurInter`, [req.params.ref]);
  out.interventions = inter;
  res.json(out);
}));

// ── Réception d'une demande (client lui-même, ou administration pour un appel téléphonique) ──
router.post('/', validate(z.object({
  idCli: uuid.optional(),
  frequence: z.string().trim().min(2).max(50),
  description: z.string().trim().min(5, 'Décrivez brièvement le besoin.').max(500),
})), wrap(async (req, res) => {
  const v = req.valid;
  let idCli;
  if (req.user.role === 'client') idCli = req.user.clientId;
  else {
    if (!v.idCli) throw badRequest('Le client est obligatoire.');
    idCli = v.idCli;
  }
  const ref = await withTransaction(async (conn) => {
    const [clis] = await conn.query('SELECT StatutCli FROM CLIENT WHERE IdCli = ? FOR UPDATE', [idCli]);
    const cli = clis[0];
    if (!cli) throw notFound('Client');
    if (cli.StatutCli !== 'Actif') throw conflict('Ce client est inactif.');
    const today = todayISO();
    const year = Number(today.slice(0, 4));
    const [last] = await conn.query(
      'SELECT RefDem FROM DEMANDE WHERE RefDem LIKE ? ORDER BY RefDem DESC LIMIT 1 FOR UPDATE', [`DEM-${year}-%`]);
    const newRef = wf.nextDemandeRef(year, last[0] && last[0].RefDem);
    await conn.query(
      `INSERT INTO DEMANDE (RefDem, DateDem, FreqDem, StatDem, DescDem, IdCli) VALUES (?,?,?,?,?,?)`,
      [newRef, today, v.frequence, 'Reçue', v.description, idCli]);
    return newRef;
  });
  res.status(201).json({ ref });
}));

// ── Estimation préliminaire (administration) ───────────────────────────────
router.post('/:ref/estimation', admin, validate(z.object({
  typePropriete: z.string().trim().min(2).max(30),
  superficie: z.number().int().positive().max(100000),
  nbPieces: z.number().int().min(0).max(99),
  nbSallesBain: z.number().int().min(0).max(99),
  etatGeneral: z.enum(ETATS),
  complexite: z.enum(COMPLEXITES),
  besoinsPart: z.string().trim().max(255).nullish(),
  idCollect: uuid.optional(),
})), wrap(async (req, res) => {
  const v = req.valid;
  const dem = await loadDemande(req.params.ref, req.user);
  if (dem.statut !== 'Reçue') throw conflict("L'estimation n'est possible que pour une demande reçue.");
  const idCollect = v.idCollect || dem.collectionId;
  let grille = null;
  if (idCollect) {
    const [c] = await pool.query('SELECT GrilleCollect FROM COLLECTION WHERE IdCollect = ?', [idCollect]);
    if (!c[0]) throw notFound('Collection');
    grille = c[0].GrilleCollect;
  }
  const result = estimate(v, grille ?? { tauxHoraire: 40, minimum: 0 });
  const id = crypto.randomUUID();
  await pool.query(
    `INSERT INTO ESTIMATION (IdEstim, TypePropriete, Superficie, NbPieces, NbSallesBain, EtatGeneral, BesoinsPart,
                             ComplexServ, MontantEstime, RefDem) VALUES (?,?,?,?,?,?,?,?,?,?)`,
    [id, v.typePropriete, v.superficie, v.nbPieces, v.nbSallesBain, v.etatGeneral, v.besoinsPart || null,
     v.complexite, result.montantEstime, req.params.ref]);
  res.status(201).json({ id, ...result, preliminaire: true, grille: grille ? parseGrille(grille) : null });
}));

// ── Analyse : rejet motivé ─────────────────────────────────────────────────
router.post('/:ref/rejeter', admin, validate(z.object({ motif: z.string().trim().min(5).max(255) })),
  wrap(async (req, res) => {
    await withTransaction(async (conn) => {
      const [rows] = await conn.query('SELECT StatDem FROM DEMANDE WHERE RefDem = ? FOR UPDATE', [req.params.ref]);
      if (!rows[0]) throw notFound('Demande');
      if (!wf.canTransition(wf.DEMANDE, rows[0].StatDem, 'Rejetée')) {
        throw conflict(`Une demande « ${rows[0].StatDem} » ne peut pas être rejetée.`);
      }
      await conn.query('UPDATE DEMANDE SET StatDem=?, MotifRejet=? WHERE RefDem=?', ['Rejetée', req.valid.motif, req.params.ref]);
    });
    res.json({ ok: true });
  }));

// ── Validation : choix de la collection + proposition au client ────────────
router.post('/:ref/proposer', admin, validate(z.object({
  idCollect: uuid,
  montantFinal: z.number().positive().max(1000000),
})), wrap(async (req, res) => {
  await withTransaction(async (conn) => {
    const [rows] = await conn.query('SELECT StatDem FROM DEMANDE WHERE RefDem = ? FOR UPDATE', [req.params.ref]);
    if (!rows[0]) throw notFound('Demande');
    if (!wf.canTransition(wf.DEMANDE, rows[0].StatDem, 'Proposée')) {
      throw conflict(`Une demande « ${rows[0].StatDem} » ne peut pas être proposée.`);
    }
    const [col] = await conn.query('SELECT 1 FROM COLLECTION WHERE IdCollect = ?', [req.valid.idCollect]);
    if (!col[0]) throw notFound('Collection');
    const [est] = await conn.query('SELECT IdEstim FROM ESTIMATION WHERE RefDem = ? ORDER BY DateEstim DESC LIMIT 1', [req.params.ref]);
    if (!est[0]) throw conflict("Calculez d'abord une estimation avant de proposer un tarif.");
    await conn.query('UPDATE ESTIMATION SET MontantFinal = ? WHERE IdEstim = ?', [req.valid.montantFinal, est[0].IdEstim]);
    await conn.query('UPDATE DEMANDE SET StatDem=?, IdCollect=? WHERE RefDem=?', ['Proposée', req.valid.idCollect, req.params.ref]);
  });
  res.json({ ok: true });
}));

// ── Décision du client (lui-même, ou l'administration après un appel) ──────
router.post('/:ref/repondre', validate(z.object({ decision: z.enum(['accepter', 'refuser']) })),
  wrap(async (req, res) => {
    const target = req.valid.decision === 'accepter' ? 'Acceptée' : 'Refusée';
    await withTransaction(async (conn) => {
      const [rows] = await conn.query('SELECT StatDem, IdCli FROM DEMANDE WHERE RefDem = ? FOR UPDATE', [req.params.ref]);
      const dem = rows[0];
      if (!dem || (req.user.role === 'client' && dem.IdCli !== req.user.clientId)) throw notFound('Demande');
      if (!wf.canTransition(wf.DEMANDE, dem.StatDem, target)) {
        throw conflict(`Une demande « ${dem.StatDem} » ne peut pas être ${target === 'Acceptée' ? 'acceptée' : 'refusée'}.`);
      }
      await conn.query('UPDATE DEMANDE SET StatDem=? WHERE RefDem=?', [target, req.params.ref]);
    });
    res.json({ ok: true, statut: target });
  }));

module.exports = router;
