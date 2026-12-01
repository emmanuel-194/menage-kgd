'use strict';
// Données de DÉMONSTRATION (jamais en production). Les noms, adresses et téléphones sont fictifs.
// Les services et grilles tarifaires sont des exemples à remplacer par ceux de Ménage KGD.
const bcrypt = require('bcryptjs');
const crypto = require('crypto');
const config = require('../src/config');
const { pool } = require('../src/db');
const { todayISO } = require('../src/lib/time');
const { nextDemandeRef } = require('../src/lib/workflow');

const PASSWORD = 'Kgd@2026!';
const uid = () => crypto.randomUUID();

function addDays(iso, n) {
  const d = new Date(`${iso}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}

(async () => {
  if (config.isProd) { console.error('Refusé en production.'); process.exit(1); }
  const [[{ n }]] = await pool.query('SELECT COUNT(*) n FROM ROLE');
  if (n > 0) { console.error('La base contient déjà des données. Lancez « npm run db:init » pour repartir de zéro.'); process.exit(1); }

  const today = todayISO();
  const hash = await bcrypt.hash(PASSWORD, 10);
  const q = (sql, p) => pool.query(sql, p);

  // Rôles
  const role = { admin: uid(), employe: uid(), client: uid() };
  await q('INSERT INTO ROLE VALUES (?,?,?),(?,?,?),(?,?,?)', [
    role.admin, 'Administrateur / Direction', 'Direction stratégique et pôle Gestion et opérations : accès complet.',
    role.employe, 'Employé', 'Équipe opérationnelle : consulte ses interventions et signale début et fin.',
    role.client, 'Client', 'Formule ses demandes, suit leur état, accepte ou refuse la proposition et note le service.']);

  // Collections + services
  const catalogue = [
    ['Émeraude', '#10B981', 'Entretien régulier', 38, 90, 'Résidentiel', [
      ['Entretien hebdomadaire', 'Passage chaque semaine, toutes les pièces'],
      ['Entretien aux deux semaines', 'Passage aux deux semaines'],
      ['Entretien mensuel', 'Passage mensuel complet'],
      ['Entretien condo / appartement', 'Formule adaptée aux petites surfaces']]],
    ['Rubis', '#E11D48', 'Grand ménage et interventions approfondies', 45, 150, 'Résidentiel', [
      ['Grand ménage de printemps', 'Nettoyage en profondeur de toute la maison'],
      ['Ménage après déménagement', 'Logement vidé, prêt pour les prochains occupants'],
      ['Ménage après rénovation', 'Retrait des poussières et résidus de chantier'],
      ['Cuisine et salles de bain approfondies', 'Détartrage, dégraissage, désinfection']]],
    ['Diamant', '#38BDF8', 'Services plus complets et minutieux', 52, 180, 'Résidentiel', [
      ['Service signature', 'Prestation complète, finitions détaillées'],
      ['Nettoyage détaillé', 'Plinthes, cadres, luminaires, boiseries'],
      ['Désinfection complète', 'Surfaces à contact fréquent et sanitaires'],
      ['Électroménagers intérieur', 'Four, réfrigérateur, lave-vaisselle']]],
    ['Saphir', '#2563EB', 'Services commerciaux', 48, 120, 'Commercial', [
      ['Bureaux', 'Entretien régulier de bureaux'],
      ['Commerce de détail', 'Planchers, vitrines, aires de vente'],
      ['Clinique / cabinet', 'Entretien avec protocole d\'hygiène'],
      ['Aires communes d\'immeuble', 'Halls, escaliers, corridors']]],
    ['Perle', '#A78BFA', 'Services complémentaires ou à la carte', 42, 60, 'Résidentiel', [
      ['Lavage de vitres', 'Vitres intérieures et extérieures'],
      ['Nettoyage de tapis', 'Extraction à l\'eau chaude'],
      ['Nettoyage de four', 'Four et hotte'],
      ['Rangement et organisation', 'Garde-robes, garde-manger, garage']]],
  ];
  const col = {}; const svc = {};
  for (const [nom, couleur, desc, taux, min, type, services] of catalogue) {
    const id = uid(); col[nom] = id;
    await q('INSERT INTO COLLECTION VALUES (?,?,?,?,?)', [id, nom, JSON.stringify({ tauxHoraire: taux, minimum: min }), desc, couleur]);
    svc[nom] = [];
    for (const [libel, d] of services) {
      const sid = uid(); svc[nom].push(sid);
      await q('INSERT INTO SERVICE VALUES (?,?,?,?,?)', [sid, libel, d, type, id]);
    }
  }

  // Comptes administrateurs (les deux cofondateurs)
  const admins = [['madorant@menagekgd.test'], ['katarina@menagekgd.test']];
  for (const [email] of admins) {
    await q('INSERT INTO COMPTE_UTILISATEUR (IdCmptUtil, EmailCmptUtil, MdpCmptUtil, IdRole) VALUES (?,?,?,?)', [uid(), email, hash, role.admin]);
  }

  // Employés
  const employes = [
    ['Diallo', 'Aminata', 'Émeraude', 0, 'Actif'], ['Ouellet', 'Jean-Marc', 'Émeraude', 1, 'Actif'],
    ['Konaté', 'Fatou', 'Rubis', 0, 'Actif'], ['Mensah', 'Kevin', 'Saphir', 0, 'Actif'],
    ['Pelletier', 'Marie-Ève', 'Diamant', 0, 'Actif'], ['Kouassi', 'Yao', 'Perle', 0, 'En congé'],
  ];
  const emp = [];
  let i = 0;
  for (const [nom, prenom, collection, k, etat] of employes) {
    const idC = uid(); const id = uid();
    const email = `${prenom.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z]/g, '')}@menagekgd.test`;
    await q('INSERT INTO COMPTE_UTILISATEUR (IdCmptUtil, EmailCmptUtil, MdpCmptUtil, IdRole) VALUES (?,?,?,?)', [idC, email, hash, role.employe]);
    await q('INSERT INTO EMPLOYE VALUES (?,?,?,?,?,?,?,?,?)',
      [id, nom, prenom, `418-555-01${10 + i}`, email, etat, "Agent d'entretien", idC, svc[collection][k]]);
    emp.push(id); i++;
  }
  // Disponibilités déclarées pour Aminata sur la semaine à venir
  for (let d = 0; d < 6; d++) {
    await q('INSERT INTO DISPONIBILITE VALUES (?,?,?,?,?)', [uid(), addDays(today, d), '08:00', '17:00', emp[0]]);
  }

  // Clients
  const clients = [
    ['Tremblay', 'Sophie', '245 rue Saint-Joseph Est, Québec, QC', 'Résidentiel', 'Chien amical, clé sous le pot de fleurs.', true],
    ['Gagnon', 'Luc', '88 avenue Cartier, Québec, QC', 'Résidentiel', null, false],
    ['Roy', 'Isabelle', '1520 chemin Sainte-Foy, Québec, QC', 'Résidentiel', 'Éviter les produits parfumés.', false],
    ['Côté', 'Martin', '12 rue des Érables, Lévis, QC', 'Résidentiel', null, false],
    ['Bouchard', 'Nadia', '470 boulevard Charest Ouest, Québec, QC', 'Résidentiel', 'Code d\'entrée : à demander à la réception.', false],
    ['Gauthier', 'Clinique Dentaire', '300 rue Saint-Paul, Québec, QC', 'Commercial', 'Accès après 18 h seulement.', false],
    ['Morin', 'Antoine', '95 rue de la Couronne, Québec, QC', 'Résidentiel', null, false],
    ['Lavoie', 'Boutique Aurore', '640 rue Saint-Jean, Québec, QC', 'Commercial', null, false],
  ];
  const cli = [];
  let c = 0;
  for (const [nom, prenom, adresse, type, inst, withAccount] of clients) {
    const id = uid(); let idC = null;
    const email = `${prenom.toLowerCase().replace(/[^a-z]/g, '')}.${nom.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '')}@exemple.test`;
    if (withAccount) {
      idC = uid();
      await q('INSERT INTO COMPTE_UTILISATEUR (IdCmptUtil, EmailCmptUtil, MdpCmptUtil, IdRole) VALUES (?,?,?,?)', [idC, 'sophie@exemple.test', hash, role.client]);
    }
    await q('INSERT INTO CLIENT (IdCli, NomCli, PrenCli, TelCli, EmailCli, AdresCli, InstCli, TypeCli, IdCmptUtil) VALUES (?,?,?,?,?,?,?,?,?)',
      [id, nom, prenom, `418-555-02${10 + c}`, withAccount ? 'sophie@exemple.test' : email, adresse, inst, type, idC]);
    cli.push({ id, adresse, idC }); c++;
  }

  // Demandes
  const year = Number(today.slice(0, 4)); let last = null;
  async function demande(client, daysAgo, statut, freq, desc, extra = {}) {
    const ref = nextDemandeRef(year, last); last = ref;
    await q('INSERT INTO DEMANDE (RefDem, DateDem, FreqDem, StatDem, DescDem, IdCollect, MotifRejet, IdCli) VALUES (?,?,?,?,?,?,?,?)',
      [ref, addDays(today, -daysAgo), freq, statut, desc, extra.collection ? col[extra.collection] : null, extra.motif || null, cli[client].id]);
    if (extra.estim) {
      const [sup, pieces, sdb, etat, comp, est, fin] = extra.estim;
      await q('INSERT INTO ESTIMATION (IdEstim, TypePropriete, Superficie, NbPieces, NbSallesBain, EtatGeneral, ComplexServ, MontantEstime, MontantFinal, RefDem) VALUES (?,?,?,?,?,?,?,?,?,?)',
        [uid(), extra.propriete || 'Maison', sup, pieces, sdb, etat, comp, est, fin ?? null, ref]);
    }
    return ref;
  }
  const admin = (await q('SELECT IdCmptUtil FROM COMPTE_UTILISATEUR WHERE EmailCmptUtil = ?', ['madorant@menagekgd.test']))[0][0].IdCmptUtil;

  async function intervention(ref, clientIdx, collection, svcIdx, dayOffset, heure, duree, statut, emps, extra = {}) {
    const id = uid(); const date = addDays(today, dayOffset);
    await q(`INSERT INTO INTERVENTION (IdInter, AdrInter, ConsInter, StatInter, DurInter, HeurInter, DateInter, HeureDebutReel, HeureFinReel, RefDem, IdServ)
             VALUES (?,?,?,?,?,?,?,?,?,?,?)`,
      [id, cli[clientIdx].adresse, extra.consignes || null, statut, duree, heure, date, extra.debut || null, extra.fin || null, ref, svc[collection][svcIdx]]);
    for (const e of emps) await q('INSERT INTO AFFECTER VALUES (?,?)', [emp[e], id]);
    await q('INSERT INTO RENDEZVOUS VALUES (?,?,?,?,?,?,?)',
      [uid(), date, heure, duree, catalogue.find((x) => x[0] === collection)[6][svcIdx][0], statut === 'À confirmer' ? 'À confirmer' : statut === 'Annulée' ? 'Annulé' : 'Confirmé', ref]);
    await q('INSERT INTO HISTOSTATUT VALUES (?,?,?,?,?,?)', [uid(), `${addDays(today, dayOffset - 5)} 09:00:00`, null, 'À confirmer', id, admin]);
    if (statut !== 'À confirmer') {
      await q('INSERT INTO HISTOSTATUT VALUES (?,?,?,?,?,?)', [uid(), `${addDays(today, dayOffset - 3)} 10:00:00`, 'À confirmer', statut === 'Annulée' ? 'Annulée' : 'Confirmée', id, admin]);
    }
    if (extra.note) {
      await q('INSERT INTO NOTE (IdNote, ContenuNote, DateNote, TypeNote, NoteSatisf, IdInter, IdCmptUtil) VALUES (?,?,?,?,?,?,?)',
        [uid(), extra.noteTexte || `Satisfaction : ${extra.note}/5`, `${date} 20:00:00`, 'Satisfaction', extra.note, id, admin]);
    }
    if (extra.observation) {
      await q('INSERT INTO NOTE (IdNote, ContenuNote, DateNote, TypeNote, IdInter, IdCmptUtil) VALUES (?,?,?,?,?,?)',
        [uid(), extra.observation, `${date} 16:00:00`, 'Observation', id, admin]);
    }
    return id;
  }

  await demande(1, 0, 'Reçue', 'Aux deux semaines', 'Appartement 4 1/2, entretien régulier, deux chats.');
  await demande(2, 1, 'Reçue', 'Ponctuel', 'Grand ménage avant la vente de la maison, 3 étages.',
    { estim: [220, 9, 3, 'Sale', 'Élevée', 515, null] });
  await demande(3, 2, 'Proposée', 'Hebdomadaire', 'Entretien hebdomadaire de condo.',
    { collection: 'Émeraude', propriete: 'Condo', estim: [85, 4, 1, 'Normal', 'Simple', 112, 110] });
  await demande(4, 6, 'Rejetée', 'Ponctuel', 'Nettoyage de chantier industriel.',
    { motif: 'Service hors du périmètre de Ménage KGD (chantier industriel).' });
  await demande(0, 9, 'Refusée', 'Mensuel', 'Entretien mensuel.',
    { collection: 'Émeraude', estim: [110, 5, 2, 'Normal', 'Simple', 150, 150] });

  const d1 = await demande(0, 30, 'Acceptée', 'Hebdomadaire', 'Entretien hebdomadaire de la maison.',
    { collection: 'Émeraude', estim: [120, 6, 2, 'Normal', 'Simple', 140, 135] });
  await intervention(d1, 0, 'Émeraude', 0, -14, '09:00', 3, 'Terminée', [0], { debut: '09:04', fin: '12:01', note: 5, noteTexte: 'Très satisfaite, merci !', observation: 'Tout est en ordre, chat dans la chambre.' });
  await intervention(d1, 0, 'Émeraude', 0, -7, '09:00', 3, 'Terminée', [0], { debut: '09:00', fin: '12:10', note: 4 });
  await intervention(d1, 0, 'Émeraude', 0, 0, '09:00', 3, 'Confirmée', [0], { consignes: 'Clé sous le pot de fleurs. Chien amical.' });
  await intervention(d1, 0, 'Émeraude', 0, 7, '09:00', 3, 'À confirmer', [0]);

  const d2 = await demande(4, 12, 'Acceptée', 'Ponctuel', 'Grand ménage de printemps.',
    { collection: 'Rubis', estim: [160, 8, 2, 'Sale', 'Moyenne', 420, 400] });
  await intervention(d2, 4, 'Rubis', 0, 2, '08:30', 6, 'Confirmée', [2, 1], { consignes: 'Code d\'entrée à demander à la réception.' });

  const d3 = await demande(5, 20, 'Acceptée', 'Hebdomadaire', 'Entretien de clinique après les heures.',
    { collection: 'Saphir', propriete: 'Commerce', estim: [180, 8, 3, 'Normal', 'Moyenne', 360, 340] });
  await intervention(d3, 5, 'Saphir', 2, -3, '18:00', 2.5, 'Terminée', [3], { debut: '18:05', fin: '20:35', observation: 'Salle 2 : désinfectant presque épuisé.' });
  await intervention(d3, 5, 'Saphir', 2, 0, '18:00', 2.5, 'Confirmée', [3], { consignes: 'Accès après 18 h. Protocole d\'hygiène affiché à la réception.' });
  await intervention(d3, 5, 'Saphir', 2, 7, '18:00', 2.5, 'À confirmer', [3]);

  const d4 = await demande(6, 8, 'Acceptée', 'Ponctuel', 'Service complet avant réception familiale.',
    { collection: 'Diamant', estim: [140, 7, 2, 'Normal', 'Moyenne', 390, 380] });
  await intervention(d4, 6, 'Diamant', 0, 3, '13:00', 5, 'À confirmer', [4]);
  await intervention(d4, 6, 'Diamant', 0, -1, '13:00', 5, 'Annulée', [4], {});

  console.log('Données de démonstration créées.\n');
  console.log(`Mot de passe de tous les comptes : ${PASSWORD}`);
  console.log('  Administrateur : madorant@menagekgd.test  /  katarina@menagekgd.test');
  console.log('  Employé        : aminata@menagekgd.test (a une intervention aujourd\'hui)');
  console.log('  Client         : sophie@exemple.test');
  await pool.end();
})().catch(async (e) => { console.error(e); await pool.end().catch(() => {}); process.exit(1); });
