'use strict';
// Aide à la détection des conflits d'horaire (planification).
// Fonctions pures : aucune dépendance à la base, testables isolément.

function toMinutes(hhmm) {
  const [h, m] = String(hhmm).split(':').map(Number);
  return h * 60 + m;
}

function slot(heure, dureeHeures) {
  const start = toMinutes(heure);
  return { start, end: start + Math.round(Number(dureeHeures) * 60) };
}

function overlaps(a, b) {
  return a.start < b.end && b.start < a.end;
}

/**
 * @param {object}   p
 * @param {string}   p.heure            'HH:MM'
 * @param {number}   p.duree            en heures
 * @param {Array}    p.employes         [{ id, nom, etat }]
 * @param {Array}    p.occupations      interventions déjà planifiées ce jour-là :
 *                                      [{ idInter, idEmp, heure, duree, statut }]
 * @param {Array}    p.disponibilites   disponibilités déclarées ce jour-là :
 *                                      [{ idEmp, debut, fin }]
 * @param {string=}  p.ignorerInter     intervention en cours de modification
 * @returns {{conflits: Array, avertissements: Array}}
 *   conflits       : bloquants (employé indisponible, double affectation)
 *   avertissements : à signaler (hors des disponibilités déclarées)
 */
function detectConflicts({ heure, duree, employes, occupations, disponibilites, ignorerInter }) {
  const wanted = slot(heure, duree);
  const conflits = [];
  const avertissements = [];

  if (wanted.end > 24 * 60) {
    conflits.push({ type: 'horaire', message: "L'intervention dépasse minuit." });
  }

  for (const emp of employes) {
    if (emp.etat !== 'Actif') {
      conflits.push({
        type: 'etat', idEmp: emp.id,
        message: `${emp.nom} n'est pas disponible (état : ${emp.etat}).`,
      });
      continue;
    }

    for (const occ of occupations) {
      if (occ.idEmp !== emp.id) continue;
      if (occ.idInter === ignorerInter) continue;
      if (occ.statut === 'Annulée') continue;
      if (overlaps(wanted, slot(occ.heure, occ.duree))) {
        conflits.push({
          type: 'chevauchement', idEmp: emp.id, idInter: occ.idInter,
          message: `${emp.nom} est déjà affecté(e) de ${occ.heure} à ${fromMinutes(slot(occ.heure, occ.duree).end)}.`,
        });
      }
    }

    const declared = disponibilites.filter((d) => d.idEmp === emp.id);
    if (declared.length > 0) {
      const fits = declared.some((d) => toMinutes(d.debut) <= wanted.start && wanted.end <= toMinutes(d.fin));
      if (!fits) {
        avertissements.push({
          type: 'hors_disponibilite', idEmp: emp.id,
          message: `Ce créneau est en dehors des disponibilités déclarées par ${emp.nom}.`,
        });
      }
    }
  }
  return { conflits, avertissements };
}

function fromMinutes(min) {
  const h = Math.floor(min / 60) % 24;
  const m = min % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
}

module.exports = { toMinutes, slot, overlaps, detectConflicts, fromMinutes };
