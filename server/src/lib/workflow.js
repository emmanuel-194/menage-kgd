'use strict';
// Statuts et transitions autorisées (dictionnaire de données du mémoire).

const DEMANDE = {
  'Reçue': ['Rejetée', 'Proposée'],
  'Proposée': ['Acceptée', 'Refusée'],
  'Rejetée': [],
  'Acceptée': [],
  'Refusée': [],
};

const INTERVENTION = {
  'À confirmer': ['Confirmée', 'Annulée'],
  'Confirmée': ['En cours', 'Annulée'],
  'En cours': ['Terminée'],
  'Terminée': [],
  'Annulée': [],
};

const RDV_FROM_INTERVENTION = {
  'À confirmer': 'À confirmer',
  'Confirmée': 'Confirmé',
  'En cours': 'Confirmé',
  'Terminée': 'Confirmé',
  'Annulée': 'Annulé',
};

function canTransition(map, from, to) {
  return Array.isArray(map[from]) && map[from].includes(to);
}

/** RefDem suivante : DEM-AAAA-NNNN (13 caractères, limite du mémoire : 15). */
function nextDemandeRef(year, lastRef) {
  const prefix = `DEM-${year}-`;
  let n = 0;
  if (lastRef && lastRef.startsWith(prefix)) {
    n = parseInt(lastRef.slice(prefix.length), 10) || 0;
  }
  return `${prefix}${String(n + 1).padStart(4, '0')}`;
}

module.exports = { DEMANDE, INTERVENTION, RDV_FROM_INTERVENTION, canTransition, nextDemandeRef };
