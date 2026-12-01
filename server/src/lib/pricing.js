'use strict';
// Estimation PRÉLIMINAIRE d'une prestation. Le tarif final reste validé par la direction
// (MontantFinal). Les coefficients sont une heuristique de départ, à calibrer avec Ménage KGD.

const COEF_ETAT = { 'Propre': 0.9, 'Normal': 1, 'Sale': 1.3, 'Très sale': 1.6 };
const COEF_COMPLEXITE = { 'Simple': 1, 'Moyenne': 1.15, 'Élevée': 1.35 };

const M2_PAR_HEURE = 40;      // surface nettoyée par heure et par personne
const H_PAR_PIECE = 0.15;
const H_PAR_SALLE_DE_BAIN = 0.4;

const ETATS = Object.keys(COEF_ETAT);
const COMPLEXITES = Object.keys(COEF_COMPLEXITE);

function parseGrille(grille) {
  try {
    const g = typeof grille === 'string' ? JSON.parse(grille) : grille;
    const taux = Number(g.tauxHoraire);
    const min = Number(g.minimum);
    if (!(taux > 0)) throw new Error('taux');
    return { tauxHoraire: taux, minimum: min >= 0 ? min : 0 };
  } catch {
    return { tauxHoraire: 40, minimum: 0 };
  }
}

function round2(n) { return Math.round(n * 100) / 100; }

function estimate({ superficie, nbPieces, nbSallesBain, etatGeneral, complexite }, grille) {
  const { tauxHoraire, minimum } = parseGrille(grille);
  const coefEtat = COEF_ETAT[etatGeneral] ?? 1;
  const coefComp = COEF_COMPLEXITE[complexite] ?? 1;
  const base = superficie / M2_PAR_HEURE + nbPieces * H_PAR_PIECE + nbSallesBain * H_PAR_SALLE_DE_BAIN;
  const heures = Math.max(1, round2(base * coefEtat * coefComp));
  const montant = Math.max(minimum, round2(heures * tauxHoraire));
  return { heuresEstimees: heures, montantEstime: montant };
}

module.exports = { estimate, parseGrille, ETATS, COMPLEXITES };
