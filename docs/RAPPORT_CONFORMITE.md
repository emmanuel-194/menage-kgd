# Rapport de conformité — Ménage KGD

## Résumé

La version livrée conserve l'architecture Flutter/Dart, Node.js/Express et MySQL et couvre les trois espaces prévus. L'écart fonctionnel prioritaire concernant la confirmation et l'annulation des rendez-vous par le client a été corrigé dans l'interface et l'API. Les règles métier pures et la syntaxe JavaScript du serveur ont été vérifiées. Les parcours complets avec Flutter, API et MySQL restent à exécuter dans un environnement local configuré.

## Comparaison avec le mémoire

| Exigence | État | Éléments observés |
|---|---|---|
| Authentification, comptes et rôles Direction / Employé / Client | Présent dans le code | JWT, hachage des mots de passe, middleware de rôle et pages distinctes |
| Demande de service, proposition et décision du client | Présent dans le code | Routes de demandes, estimation et proposition; le client accepte ou refuse une proposition |
| Planning et prévention des conflits | Présent dans le code | Vérification des chevauchements, employés inactifs et disponibilités; refus des conflits bloquants |
| Consultation des rendez-vous par le client | Présent dans le code | Liste des interventions filtrée sur l'identifiant du client connecté |
| Confirmation / annulation du rendez-vous par le client | Corrigé dans cette livraison | Actions sur les cartes client et route protégée `POST /api/interventions/:id/repondre-rendezvous` |
| Démarrage, fin, historique et satisfaction | Présent dans le code | Actions employé, historique des statuts et note de satisfaction de 1 à 5 |
| Fonctionnement complet des trois profils | À vérifier en environnement local | Le parcours authentifié n'a pas été lancé contre une base MySQL |

La route de réponse au rendez-vous est réservée au rôle client. Elle vérifie, dans la transaction de changement d'état, que l'intervention appartient bien au client connecté. Une ressource appartenant à un autre client renvoie une réponse « introuvable » afin de ne pas en révéler l'existence. La machine à états n'autorise la confirmation que depuis « À confirmer », l'annulation depuis « À confirmer » ou « Confirmée », et synchronise le rendez-vous associé ainsi que l'historique.

## Différences du MPD à refléter dans le mémoire

Le schéma livré diffère du MPD présenté dans le mémoire sur plusieurs points; le détail est aussi conservé dans `ECARTS_MEMOIRE.md`.

| Élément | Différence dans le schéma livré | Pourquoi |
|---|---|---|
| Dates et heures | Types natifs `DATE`, `TIME`, `DATETIME` plutôt que des types génériques/numériques | Tri, comparaison et calcul des créneaux |
| `DEMANDE` | Ajout de `DescDem`, `IdCollect` et `MotifRejet` | Besoin exprimé, collection choisie, motif à communiquer |
| `NOTE` | Ajout de `NoteSatisf` avec contrainte de 1 à 5 | Stocker une note exploitable conformément au besoin décrit |
| `ESTIMATION` | Ajout de `DateEstim` | Retrouver l'estimation la plus récente |
| `COLLECTION.GrilleCollect` | Petit JSON de tarif (taux horaire et minimum) | Calculer une estimation; le montant final reste validé par la direction |
| Statuts | Contraintes `CHECK` sur plusieurs statuts et valeurs | Maintenir les valeurs cohérentes |
| Rendez-vous | Créé avec l'intervention et synchronisé avec son statut | Garder le rendez-vous aligné avec le traitement de l'intervention |
| Demande « Validée » | Le flux utilise « Proposée » pour le choix de collection et l'envoi de la proposition | Conserver les cinq statuts retenus dans le dictionnaire |

À confirmer avec Ménage KGD : l'unité de superficie (m²), les tarifs et la formule d'estimation, ainsi que les données de démonstration.

## Fonctions non couvertes

Cette version ne comprend pas les notifications par courriel ou SMS, la facturation, le paiement en ligne, l'export PDF, le calendrier récurrent automatique ni le fonctionnement hors ligne. Ces éléments doivent être présentés comme des perspectives ou limites dans le mémoire, pas comme des fonctionnalités réalisées.

## Vérifications exécutées

| Vérification | Résultat |
|---|---|
| `npm test` dans `server/` | Réussi : 13 tests, 13 réussis, 0 échec. Couvre transitions métier, conflits et estimation. |
| `node --check` sur les fichiers JavaScript de `server/src/` | Réussi : aucune erreur de syntaxe signalée. |
| `flutter analyze` | Non terminé : la commande est restée sans sortie pendant plus d'une minute et a été interrompue. Aucune conclusion sur l'analyse Dart ou la compilation. |
| Tests API avec MySQL et comptes Direction / Employé / Client | Non exécutés : aucune base de test ni configuration `.env` fonctionnelle n'était disponible dans la copie de livraison. |
| Parcours complet demande → proposition → rendez-vous → intervention → satisfaction | Non exécuté de bout en bout; voir les étapes manuelles dans `DEMARRAGE_VSCODE.md`. |

Les tests réussis ne prouvent donc pas encore l'intégration HTTP, les droits avec des jetons réels, les écritures MySQL ni le bon rendu de l'interface Flutter. Ne pas lancer `npm run db:init` sur une base contenant des données à conserver : le script supprime les tables avant de les recréer.
