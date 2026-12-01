'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const wf = require('../src/lib/workflow');
const { detectConflicts, toMinutes } = require('../src/lib/scheduling');
const { estimate, parseGrille } = require('../src/lib/pricing');

test('workflow demande : transitions valides et invalides', () => {
  assert.ok(wf.canTransition(wf.DEMANDE, 'Reçue', 'Proposée'));
  assert.ok(wf.canTransition(wf.DEMANDE, 'Reçue', 'Rejetée'));
  assert.ok(wf.canTransition(wf.DEMANDE, 'Proposée', 'Acceptée'));
  assert.ok(!wf.canTransition(wf.DEMANDE, 'Reçue', 'Acceptée'), 'pas d\'acceptation sans proposition');
  assert.ok(!wf.canTransition(wf.DEMANDE, 'Rejetée', 'Proposée'));
  assert.ok(!wf.canTransition(wf.DEMANDE, 'Inconnu', 'Proposée'));
});

test('workflow intervention : cycle complet et états finaux', () => {
  const path = ['À confirmer', 'Confirmée', 'En cours', 'Terminée'];
  for (let i = 0; i < path.length - 1; i++) {
    assert.ok(wf.canTransition(wf.INTERVENTION, path[i], path[i + 1]));
  }
  assert.ok(!wf.canTransition(wf.INTERVENTION, 'À confirmer', 'En cours'), 'doit être confirmée avant');
  assert.ok(!wf.canTransition(wf.INTERVENTION, 'Terminée', 'Annulée'));
  assert.ok(!wf.canTransition(wf.INTERVENTION, 'En cours', 'Annulée'));
});

test('rendez-vous : confirmation et annulation client respectent les statuts', () => {
  assert.ok(wf.canTransition(wf.INTERVENTION, 'À confirmer', 'Confirmée'));
  assert.ok(wf.canTransition(wf.INTERVENTION, 'À confirmer', 'Annulée'));
  assert.ok(wf.canTransition(wf.INTERVENTION, 'Confirmée', 'Annulée'));
  assert.ok(!wf.canTransition(wf.INTERVENTION, 'En cours', 'Annulée'));
  assert.ok(!wf.canTransition(wf.INTERVENTION, 'Terminée', 'Confirmée'));
});

test('référence de demande', () => {
  assert.equal(wf.nextDemandeRef(2026, null), 'DEM-2026-0001');
  assert.equal(wf.nextDemandeRef(2026, 'DEM-2026-0009'), 'DEM-2026-0010');
  assert.equal(wf.nextDemandeRef(2027, 'DEM-2026-0150'), 'DEM-2027-0001', 'repart à 1 chaque année');
  assert.ok(wf.nextDemandeRef(2026, 'DEM-2026-9999').length <= 15);
});

const mireille = { id: 'e1', nom: 'Mireille T.', etat: 'Actif' };
const paul = { id: 'e2', nom: 'Paul K.', etat: 'Actif' };

test('conflits : aucun quand le créneau est libre', () => {
  const r = detectConflicts({
    heure: '14:00', duree: 2, employes: [mireille],
    occupations: [{ idInter: 'i1', idEmp: 'e1', heure: '09:00', duree: 3, statut: 'Confirmée' }],
    disponibilites: [],
  });
  assert.deepEqual(r.conflits, []);
  assert.deepEqual(r.avertissements, []);
});

test('conflits : chevauchement détecté, bords exclus', () => {
  const occ = [{ idInter: 'i1', idEmp: 'e1', heure: '09:00', duree: 3, statut: 'À confirmer' }];
  const over = detectConflicts({ heure: '11:00', duree: 2, employes: [mireille], occupations: occ, disponibilites: [] });
  assert.equal(over.conflits.length, 1);
  assert.equal(over.conflits[0].type, 'chevauchement');
  const touch = detectConflicts({ heure: '12:00', duree: 1, employes: [mireille], occupations: occ, disponibilites: [] });
  assert.equal(touch.conflits.length, 0, 'fin = début suivant n\'est pas un conflit');
});

test('conflits : intervention annulée ou modifiée ignorée', () => {
  const occ = [{ idInter: 'i1', idEmp: 'e1', heure: '09:00', duree: 3, statut: 'Annulée' }];
  assert.equal(detectConflicts({ heure: '10:00', duree: 1, employes: [mireille], occupations: occ, disponibilites: [] }).conflits.length, 0);
  const occ2 = [{ idInter: 'i2', idEmp: 'e1', heure: '09:00', duree: 3, statut: 'Confirmée' }];
  assert.equal(detectConflicts({ heure: '10:00', duree: 1, employes: [mireille], occupations: occ2, disponibilites: [], ignorerInter: 'i2' }).conflits.length, 0);
});

test('conflits : employé en congé bloque, autre employé libre OK', () => {
  const conge = { id: 'e3', nom: 'Awa D.', etat: 'En congé' };
  const r = detectConflicts({ heure: '10:00', duree: 2, employes: [conge, paul], occupations: [], disponibilites: [] });
  assert.equal(r.conflits.length, 1);
  assert.equal(r.conflits[0].type, 'etat');
});

test('conflits : hors disponibilités déclarées = avertissement non bloquant', () => {
  const dispo = [{ idEmp: 'e1', debut: '08:00', fin: '12:00' }];
  const ok = detectConflicts({ heure: '09:00', duree: 2, employes: [mireille], occupations: [], disponibilites: dispo });
  assert.equal(ok.avertissements.length, 0);
  const ko = detectConflicts({ heure: '11:00', duree: 2, employes: [mireille], occupations: [], disponibilites: dispo });
  assert.equal(ko.conflits.length, 0);
  assert.equal(ko.avertissements.length, 1);
});

test('conflits : dépassement de minuit refusé', () => {
  const r = detectConflicts({ heure: '23:00', duree: 2, employes: [mireille], occupations: [], disponibilites: [] });
  assert.equal(r.conflits[0].type, 'horaire');
});

test('toMinutes', () => assert.equal(toMinutes('08:30'), 510));

test('estimation : respecte le minimum, monte avec l\'état et la complexité', () => {
  const grille = '{"tauxHoraire":40,"minimum":100}';
  const petit = estimate({ superficie: 20, nbPieces: 1, nbSallesBain: 0, etatGeneral: 'Normal', complexite: 'Simple' }, grille);
  assert.equal(petit.montantEstime, 100, 'minimum appliqué');
  const base = { superficie: 120, nbPieces: 6, nbSallesBain: 2, complexite: 'Simple' };
  const normal = estimate({ ...base, etatGeneral: 'Normal' }, grille);
  const sale = estimate({ ...base, etatGeneral: 'Très sale' }, grille);
  assert.ok(sale.montantEstime > normal.montantEstime);
  const complexe = estimate({ ...base, etatGeneral: 'Normal', complexite: 'Élevée' }, grille);
  assert.ok(complexe.montantEstime > normal.montantEstime);
  assert.ok(normal.heuresEstimees >= 1);
});

test('grille invalide : valeurs par défaut sans planter', () => {
  assert.equal(parseGrille('pas du json').tauxHoraire, 40);
  assert.equal(parseGrille('{"tauxHoraire":-5}').tauxHoraire, 40);
});
