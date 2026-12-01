'use strict';
const express = require('express');
const { pool } = require('../db');
const { requireRole } = require('../middleware/auth');
const { wrap } = require('../lib/http');
const { todayISO, nowHHMM } = require('../lib/time');

const router = express.Router();

router.get('/', requireRole('admin'), wrap(async (_req, res) => {
  const today = todayISO();
  const now = nowHHMM();

  const [demandes] = await pool.query('SELECT StatDem statut, COUNT(*) n FROM DEMANDE GROUP BY StatDem');

  // « En retard » : prévue avant maintenant mais jamais démarrée (À confirmer / Confirmée),
  // ou date passée sans clôture (En cours).
  const [[counts]] = await pool.query(
    `SELECT
       SUM(DateInter = ? AND StatInter <> 'Annulée')                                         AS aujourdhui,
       SUM(DateInter > ? AND StatInter IN ('À confirmer','Confirmée'))                       AS aVenir,
       SUM(StatInter = 'Terminée' AND DateInter >= DATE_SUB(?, INTERVAL 30 DAY))             AS realisees30j,
       SUM(StatInter IN ('À confirmer','Confirmée')
           AND (DateInter < ? OR (DateInter = ? AND HeurInter < ?)))                         AS enRetard,
       SUM(StatInter = 'En cours' AND DateInter < ?)                                         AS ouvertesEnRetard,
       SUM(StatInter = 'À confirmer' AND DateInter >= ?)                                     AS aConfirmer
     FROM INTERVENTION`,
    [today, today, today, today, today, now, today, today]);

  const [parCollection] = await pool.query(
    `SELECT c.IdCollect id, c.NomCollect nom, c.CouleurCollect couleur,
            COUNT(DISTINCT i.IdInter) interventions30j,
            ROUND(AVG(n.NoteSatisf), 2) noteMoyenne
     FROM COLLECTION c
     LEFT JOIN SERVICE s ON s.IdCollect = c.IdCollect
     LEFT JOIN INTERVENTION i ON i.IdServ = s.IdServ AND i.StatInter <> 'Annulée'
                              AND i.DateInter >= DATE_SUB(?, INTERVAL 30 DAY)
     LEFT JOIN NOTE n ON n.IdInter = i.IdInter AND n.TypeNote = 'Satisfaction'
     GROUP BY c.IdCollect, c.NomCollect, c.CouleurCollect ORDER BY c.NomCollect`, [today]);

  const [[sat]] = await pool.query(
    `SELECT ROUND(AVG(NoteSatisf), 2) moyenne, COUNT(*) nb FROM NOTE WHERE TypeNote = 'Satisfaction'`);
  const [[emp]] = await pool.query(
    `SELECT SUM(EtatEmp = 'Actif') actifs, SUM(EtatEmp <> 'Actif') indisponibles FROM EMPLOYE`);

  const statuts = { 'Reçue': 0, 'Proposée': 0, 'Acceptée': 0, 'Refusée': 0, 'Rejetée': 0 };
  for (const d of demandes) statuts[d.statut] = d.n;
  const num = (v) => Number(v || 0);

  res.json({
    date: today,
    demandes: statuts,
    interventions: {
      aujourdhui: num(counts.aujourdhui), aVenir: num(counts.aVenir), realisees30j: num(counts.realisees30j),
      enRetard: num(counts.enRetard) + num(counts.ouvertesEnRetard), aConfirmer: num(counts.aConfirmer),
    },
    satisfaction: { moyenne: sat.moyenne, nombre: sat.nb },
    employes: { actifs: num(emp.actifs), indisponibles: num(emp.indisponibles) },
    parCollection,
  });
}));

module.exports = router;
