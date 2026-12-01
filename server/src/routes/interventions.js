'use strict';
const express = require('express');
const crypto = require('crypto');
const { pool, withTransaction } = require('../db');
const { requireRole } = require('../middleware/auth');
const { notFound, conflict, forbidden, wrap, validate, uuid, dateStr, timeStr, z } = require('../lib/http');
const wf = require('../lib/workflow');
const { detectConflicts } = require('../lib/scheduling');
const { todayISO, nowHHMM } = require('../lib/time');

const router = express.Router();
const admin = requireRole('admin');

const BASE_SQL = `
  SELECT i.IdInter id, i.RefDem refDem, DATE_FORMAT(i.DateInter,'%Y-%m-%d') date,
         TIME_FORMAT(i.HeurInter,'%H:%i') heure, i.DurInter duree, i.AdrInter adresse, i.ConsInter consignes,
         i.StatInter statut,
         TIME_FORMAT(i.HeureDebutReel,'%H:%i') debutReel, TIME_FORMAT(i.HeureFinReel,'%H:%i') finReel,
         s.IdServ serviceId, s.LibelServ service,
         c.IdCollect collectionId, c.NomCollect collection, c.CouleurCollect couleur,
         cl.IdCli clientId, cl.NomCli clientNom, cl.PrenCli clientPrenom, cl.TelCli clientTelephone,
         cl.AdresCli clientAdresse, cl.InstCli clientInstructions,
         (SELECT n.NoteSatisf FROM NOTE n WHERE n.IdInter = i.IdInter AND n.TypeNote = 'Satisfaction'
            ORDER BY n.DateNote DESC LIMIT 1) satisfaction
  FROM INTERVENTION i
  JOIN SERVICE s    ON s.IdServ = i.IdServ
  JOIN COLLECTION c ON c.IdCollect = s.IdCollect
  JOIN DEMANDE d    ON d.RefDem = i.RefDem
  JOIN CLIENT cl    ON cl.IdCli = d.IdCli`;

/** Clause de portée selon le rôle : l'employé ne voit que ses interventions, le client que les siennes. */
function scopeClause(user) {
  if (user.role === 'employe') {
    return { sql: 'EXISTS (SELECT 1 FROM AFFECTER a WHERE a.IdInter = i.IdInter AND a.IdEmp = ?)', params: [user.employeId] };
  }
  if (user.role === 'client') return { sql: 'cl.IdCli = ?', params: [user.clientId] };
  return null;
}

async function attachEmployees(rows, user, conn = pool) {
  if (!rows.length) return rows;
  const [aff] = await conn.query(
    `SELECT a.IdInter idInter, e.IdEmp id, e.NomEmp nom, e.PrenEmp prenom, e.TelEmp telephone
     FROM AFFECTER a JOIN EMPLOYE e ON e.IdEmp = a.IdEmp WHERE a.IdInter IN (?) ORDER BY e.NomEmp`,
    [rows.map((r) => r.id)]);
  const byInter = new Map();
  for (const a of aff) {
    if (!byInter.has(a.idInter)) byInter.set(a.idInter, []);
    const e = { id: a.id, nom: a.nom, prenom: a.prenom };
    if (user.role === 'admin') e.telephone = a.telephone;     // coordonnées internes
    byInter.get(a.idInter).push(e);
  }
  for (const r of rows) {
    r.employes = byInter.get(r.id) || [];
    if (user.role === 'client') {
      delete r.clientInstructions; delete r.clientTelephone; delete r.clientAdresse;
    }
  }
  return rows;
}

async function loadOne(id, user, conn = pool) {
  const scope = scopeClause(user);
  const [rows] = await conn.query(
    `${BASE_SQL} WHERE i.IdInter = ? ${scope ? 'AND ' + scope.sql : ''}`, [id, ...(scope ? scope.params : [])]);
  if (!rows[0]) throw notFound('Intervention');
  await attachEmployees(rows, user, conn);
  return rows[0];
}

// ── Liste / planning ───────────────────────────────────────────────────────
router.get('/', validate(z.object({
  from: dateStr.optional(), to: dateStr.optional(),
  statut: z.enum(['À confirmer', 'Confirmée', 'En cours', 'Terminée', 'Annulée']).optional(),
  idEmp: uuid.optional(), idCollect: uuid.optional(), refDem: z.string().max(15).optional(),
}), 'query'), wrap(async (req, res) => {
  const q = req.valid;
  const where = []; const params = [];
  const scope = scopeClause(req.user);
  if (scope) { where.push(scope.sql); params.push(...scope.params); }
  if (q.from) { where.push('i.DateInter >= ?'); params.push(q.from); }
  if (q.to) { where.push('i.DateInter <= ?'); params.push(q.to); }
  if (q.statut) { where.push('i.StatInter = ?'); params.push(q.statut); }
  if (q.idCollect) { where.push('c.IdCollect = ?'); params.push(q.idCollect); }
  if (q.refDem) { where.push('i.RefDem = ?'); params.push(q.refDem); }
  if (q.idEmp && req.user.role === 'admin') {
    where.push('EXISTS (SELECT 1 FROM AFFECTER a2 WHERE a2.IdInter = i.IdInter AND a2.IdEmp = ?)'); params.push(q.idEmp);
  }
  const [rows] = await pool.query(
    `${BASE_SQL} ${where.length ? 'WHERE ' + where.join(' AND ') : ''} ORDER BY i.DateInter, i.HeurInter LIMIT 1000`, params);
  res.json(await attachEmployees(rows, req.user));
}));

// ── Détection de conflits (aide à la planification) ─────────────────────────
const slotBody = z.object({
  date: dateStr, heure: timeStr,
  duree: z.number().positive().max(24),
  employes: z.array(uuid).min(1, 'Affectez au moins un employé.').max(20),
});

/** Verrouille les employés concernés (sérialise les planifications concurrentes) puis cherche les conflits. */
async function runConflictCheck(conn, { date, heure, duree, employes, ignorerInter }) {
  const ids = [...new Set(employes)];
  const [emps] = await conn.query(
    "SELECT IdEmp id, CONCAT(PrenEmp, ' ', NomEmp) nom, EtatEmp etat FROM EMPLOYE WHERE IdEmp IN (?) FOR UPDATE", [ids]);
  if (emps.length !== ids.length) throw notFound('Employé');
  const [occupations] = await conn.query(
    `SELECT a.IdEmp idEmp, i.IdInter idInter, TIME_FORMAT(i.HeurInter,'%H:%i') heure, i.DurInter duree, i.StatInter statut
     FROM AFFECTER a JOIN INTERVENTION i ON i.IdInter = a.IdInter
     WHERE a.IdEmp IN (?) AND i.DateInter = ? AND i.StatInter <> 'Annulée'`, [ids, date]);
  const [disponibilites] = await conn.query(
    `SELECT IdEmp idEmp, TIME_FORMAT(HeureDebDispo,'%H:%i') debut, TIME_FORMAT(HeureFinDispo,'%H:%i') fin
     FROM DISPONIBILITE WHERE IdEmp IN (?) AND JourDispo = ?`, [ids, date]);
  return detectConflicts({ heure, duree, employes: emps, occupations, disponibilites, ignorerInter });
}

router.post('/verifier-conflits', admin,
  validate(slotBody.extend({ ignorerInter: uuid.optional() })),
  wrap(async (req, res) => {
    const result = await withTransaction((conn) => runConflictCheck(conn, req.valid));
    res.json({ ...result, ok: result.conflits.length === 0 });
  }));

// ── Création (planification d'une demande acceptée) ────────────────────────
const createBody = slotBody.extend({
  refDem: z.string().max(15),
  idServ: uuid,
  adresse: z.string().trim().min(5).max(255),
  consignes: z.string().trim().max(255).nullish(),
});

router.post('/', admin, validate(createBody), wrap(async (req, res) => {
  const v = req.valid;
  const id = crypto.randomUUID();
  const out = await withTransaction(async (conn) => {
    const [dem] = await conn.query('SELECT StatDem, IdCollect FROM DEMANDE WHERE RefDem = ? FOR UPDATE', [v.refDem]);
    if (!dem[0]) throw notFound('Demande');
    if (dem[0].StatDem !== 'Acceptée') throw conflict('Seule une demande acceptée peut être planifiée.');
    const [svc] = await conn.query('SELECT LibelServ, IdCollect FROM SERVICE WHERE IdServ = ?', [v.idServ]);
    if (!svc[0]) throw notFound('Service');
    if (dem[0].IdCollect && svc[0].IdCollect !== dem[0].IdCollect) {
      throw conflict('Ce service n\'appartient pas à la collection choisie pour la demande.');
    }

    const check = await runConflictCheck(conn, v);
    if (check.conflits.length) throw conflict('Conflit d\'horaire détecté.', check);

    await conn.query(
      `INSERT INTO INTERVENTION (IdInter, AdrInter, ConsInter, StatInter, DurInter, HeurInter, DateInter, RefDem, IdServ)
       VALUES (?,?,?,?,?,?,?,?,?)`,
      [id, v.adresse, v.consignes || null, 'À confirmer', v.duree, v.heure, v.date, v.refDem, v.idServ]);
    for (const idEmp of new Set(v.employes)) {
      await conn.query('INSERT INTO AFFECTER (IdEmp, IdInter) VALUES (?,?)', [idEmp, id]);
    }
    await conn.query(
      'INSERT INTO RENDEZVOUS (IdRdv, DateRdv, HeureRdv, DureeRdv, MotifRdv, StatutRdv, RefDem) VALUES (?,?,?,?,?,?,?)',
      [crypto.randomUUID(), v.date, v.heure, v.duree, svc[0].LibelServ, 'À confirmer', v.refDem]);
    await conn.query(
      'INSERT INTO HISTOSTATUT (IdHisto, AncienStatut, NouveauStatut, IdInter, IdCmptUtil) VALUES (?,?,?,?,?)',
      [crypto.randomUUID(), null, 'À confirmer', id, req.user.id]);
    return check;
  });
  res.status(201).json({ id, avertissements: out.avertissements });
}));

// ── Détail (notes + historique selon le rôle) ──────────────────────────────
router.get('/:id', wrap(async (req, res) => {
  const inter = await loadOne(req.params.id, req.user);
  const noteScope = req.user.role === 'admin' ? '' : req.user.role === 'employe'
    ? "AND n.TypeNote IN ('Observation')" : "AND n.TypeNote = 'Satisfaction'";
  const [notes] = await pool.query(
    `SELECT n.IdNote id, n.TypeNote type, n.ContenuNote contenu, n.NoteSatisf note,
            DATE_FORMAT(n.DateNote,'%Y-%m-%d %H:%i') date,
            COALESCE(CONCAT(e.PrenEmp,' ',e.NomEmp), CONCAT(c.PrenCli,' ',c.NomCli), cu.EmailCmptUtil) auteur
     FROM NOTE n
     JOIN COMPTE_UTILISATEUR cu ON cu.IdCmptUtil = n.IdCmptUtil
     LEFT JOIN EMPLOYE e ON e.IdCmptUtil = cu.IdCmptUtil
     LEFT JOIN CLIENT c ON c.IdCmptUtil = cu.IdCmptUtil
     WHERE n.IdInter = ? ${noteScope} ORDER BY n.DateNote`, [req.params.id]);
  inter.notes = notes;
  if (req.user.role === 'admin') {
    const [h] = await pool.query(
      `SELECT DATE_FORMAT(h.DateHisto,'%Y-%m-%d %H:%i') date, h.AncienStatut ancien, h.NouveauStatut nouveau,
              COALESCE(CONCAT(e.PrenEmp,' ',e.NomEmp), CONCAT(c.PrenCli,' ',c.NomCli), cu.EmailCmptUtil) auteur
       FROM HISTOSTATUT h
       JOIN COMPTE_UTILISATEUR cu ON cu.IdCmptUtil = h.IdCmptUtil
       LEFT JOIN EMPLOYE e ON e.IdCmptUtil = cu.IdCmptUtil
       LEFT JOIN CLIENT c ON c.IdCmptUtil = cu.IdCmptUtil
       WHERE h.IdInter = ? ORDER BY h.DateHisto`, [req.params.id]);
    inter.historique = h;
  }
  res.json(inter);
}));

// ── Modification / replanification ─────────────────────────────────────────
router.put('/:id', admin, validate(slotBody.extend({
  adresse: z.string().trim().min(5).max(255),
  consignes: z.string().trim().max(255).nullish(),
})), wrap(async (req, res) => {
  const v = req.valid;
  const out = await withTransaction(async (conn) => {
    const [rows] = await conn.query('SELECT StatInter, RefDem, DateInter, HeurInter FROM INTERVENTION WHERE IdInter = ? FOR UPDATE', [req.params.id]);
    if (!rows[0]) throw notFound('Intervention');
    if (!['À confirmer', 'Confirmée'].includes(rows[0].StatInter)) {
      throw conflict(`Une intervention « ${rows[0].StatInter} » ne peut plus être modifiée.`);
    }
    const check = await runConflictCheck(conn, { ...v, ignorerInter: req.params.id });
    if (check.conflits.length) throw conflict('Conflit d\'horaire détecté.', check);

    await conn.query(
      'UPDATE INTERVENTION SET AdrInter=?, ConsInter=?, DurInter=?, HeurInter=?, DateInter=? WHERE IdInter=?',
      [v.adresse, v.consignes || null, v.duree, v.heure, v.date, req.params.id]);
    await conn.query('DELETE FROM AFFECTER WHERE IdInter = ?', [req.params.id]);
    for (const idEmp of new Set(v.employes)) {
      await conn.query('INSERT INTO AFFECTER (IdEmp, IdInter) VALUES (?,?)', [idEmp, req.params.id]);
    }
    // Le rendez-vous suit l'intervention (même demande, ancien créneau) et redevient « à confirmer ».
    await conn.query(
      `UPDATE RENDEZVOUS SET DateRdv=?, HeureRdv=?, DureeRdv=?, StatutRdv='À confirmer'
       WHERE RefDem = ? AND DateRdv = ? AND HeureRdv = ? AND StatutRdv <> 'Annulé' LIMIT 1`,
      [v.date, v.heure, v.duree, rows[0].RefDem, rows[0].DateInter, rows[0].HeurInter]);
    if (rows[0].StatInter === 'Confirmée') {
      await conn.query('UPDATE INTERVENTION SET StatInter = ? WHERE IdInter = ?', ['À confirmer', req.params.id]);
      await conn.query(
        'INSERT INTO HISTOSTATUT (IdHisto, AncienStatut, NouveauStatut, IdInter, IdCmptUtil) VALUES (?,?,?,?,?)',
        [crypto.randomUUID(), 'Confirmée', 'À confirmer', req.params.id, req.user.id]);
    }
    return check;
  });
  res.json({ ok: true, avertissements: out.avertissements });
}));

// ── Changements de statut ──────────────────────────────────────────────────
async function changeStatus(req, target, { extra, check } = {}) {
  return withTransaction(async (conn) => {
    const [rows] = await conn.query(
      `SELECT i.StatInter, i.RefDem, i.DateInter, i.HeurInter, d.IdCli clientId
       FROM INTERVENTION i JOIN DEMANDE d ON d.RefDem = i.RefDem
       WHERE i.IdInter = ? FOR UPDATE`, [req.params.id]);
    const cur = rows[0];
    if (!cur) throw notFound('Intervention');

    if (req.user.role === 'client' && cur.clientId !== req.user.clientId) {
      throw notFound('Intervention');                         // ne pas révéler l'existence d'autrui
    }
    if (req.user.role === 'employe') {
      const [a] = await conn.query('SELECT 1 FROM AFFECTER WHERE IdInter = ? AND IdEmp = ?', [req.params.id, req.user.employeId]);
      if (!a[0]) throw notFound('Intervention');            // ne pas révéler l'existence
    }
    if (!wf.canTransition(wf.INTERVENTION, cur.StatInter, target)) {
      throw conflict(`Impossible de passer de « ${cur.StatInter} » à « ${target} ».`);
    }
    if (check) check(cur);

    const sets = ['StatInter = ?']; const params = [target];
    if (extra) { for (const [col, val] of Object.entries(extra)) { sets.push(`${col} = ?`); params.push(val); } }
    await conn.query(`UPDATE INTERVENTION SET ${sets.join(', ')} WHERE IdInter = ?`, [...params, req.params.id]);
    await conn.query(
      'INSERT INTO HISTOSTATUT (IdHisto, AncienStatut, NouveauStatut, IdInter, IdCmptUtil) VALUES (?,?,?,?,?)',
      [crypto.randomUUID(), cur.StatInter, target, req.params.id, req.user.id]);
    // Le rendez-vous associé suit le statut de l'intervention.
    const rdvStatus = wf.RDV_FROM_INTERVENTION[target];
    await conn.query(
      `UPDATE RENDEZVOUS SET StatutRdv = ?
       WHERE RefDem = ? AND DateRdv = ? AND HeureRdv = ? AND StatutRdv <> 'Annulé' LIMIT 1`,
      [rdvStatus, cur.RefDem, cur.DateInter, cur.HeurInter]);
  });
}

router.post('/:id/statut', admin, validate(z.object({ statut: z.enum(['Confirmée', 'Annulée']) })),
  wrap(async (req, res) => {
    await changeStatus(req, req.valid.statut);
    res.json({ ok: true });
  }));

// Le client confirme ou annule uniquement un rendez-vous lié à l'une de ses demandes.
router.post('/:id/repondre-rendezvous', requireRole('client'),
  validate(z.object({ decision: z.enum(['confirmer', 'annuler']) })),
  wrap(async (req, res) => {
    const statut = req.valid.decision === 'confirmer' ? 'Confirmée' : 'Annulée';
    await changeStatus(req, statut);
    res.json({ ok: true, statut });
  }));

router.post('/:id/demarrer', requireRole('admin', 'employe'), wrap(async (req, res) => {
  await changeStatus(req, 'En cours', {
    extra: { HeureDebutReel: nowHHMM() },
    check: (cur) => {
      if (req.user.role === 'employe' && cur.DateInter !== todayISO()) {
        throw conflict("Une intervention ne peut être démarrée que le jour prévu.");
      }
    },
  });
  res.json({ ok: true, heure: nowHHMM() });
}));

router.post('/:id/terminer', requireRole('admin', 'employe'),
  validate(z.object({ observation: z.string().trim().max(255).optional() })),
  wrap(async (req, res) => {
    await changeStatus(req, 'Terminée', { extra: { HeureFinReel: nowHHMM() } });
    if (req.valid.observation) {
      await pool.query(
        'INSERT INTO NOTE (IdNote, ContenuNote, TypeNote, IdInter, IdCmptUtil) VALUES (?,?,?,?,?)',
        [crypto.randomUUID(), req.valid.observation, 'Observation', req.params.id, req.user.id]);
    }
    res.json({ ok: true, heure: nowHHMM() });
  }));

// ── Notes : observation (employé), note interne (admin), satisfaction (client ou admin pour le client) ──
router.post('/:id/notes', validate(z.object({
  type: z.enum(['Observation', 'Note interne', 'Satisfaction']),
  contenu: z.string().trim().max(255).default(''),
  note: z.number().int().min(1).max(5).optional(),
})), wrap(async (req, res) => {
  const { type, contenu, note } = req.valid;
  const role = req.user.role;
  const allowed = { admin: ['Observation', 'Note interne', 'Satisfaction'], employe: ['Observation'], client: ['Satisfaction'] };
  if (!allowed[role].includes(type)) throw forbidden('Ce type de note n\'est pas autorisé pour votre rôle.');

  if (type === 'Satisfaction' && !note) throw conflict('La note de satisfaction (1 à 5) est obligatoire.');
  if (type !== 'Satisfaction' && !contenu) throw conflict('Le contenu de la note est obligatoire.');
  if (type !== 'Satisfaction' && note) throw conflict('Une note chiffrée n\'est possible que pour la satisfaction.');

  const inter = await loadOne(req.params.id, req.user);       // 404 si hors de portée du rôle
  if (type === 'Satisfaction') {
    if (inter.statut !== 'Terminée') throw conflict("La satisfaction ne peut être donnée qu'après l'intervention.");
    const [dup] = await pool.query("SELECT 1 FROM NOTE WHERE IdInter = ? AND TypeNote = 'Satisfaction'", [req.params.id]);
    if (dup[0]) throw conflict('Une note de satisfaction a déjà été enregistrée.');
  }
  const id = crypto.randomUUID();
  await pool.query(
    'INSERT INTO NOTE (IdNote, ContenuNote, TypeNote, NoteSatisf, IdInter, IdCmptUtil) VALUES (?,?,?,?,?,?)',
    [id, contenu || `Satisfaction : ${note}/5`, type, type === 'Satisfaction' ? note : null, req.params.id, req.user.id]);
  res.status(201).json({ id });
}));

module.exports = router;
