# Écarts et ajouts par rapport au mémoire

À reporter (ou à justifier) dans la partie « Réalisation » du mémoire pour que le texte et l'application disent la même chose.

## Modèle physique (MPD)

| Élément | Mémoire | Application | Raison |
|---|---|---|---|
| Types des dates et heures | AN / N | `DATE`, `TIME`, `DATETIME` | Tri, comparaison et calculs de créneaux fiables |
| `DEMANDE` | RefDem, DateDem, FreqDem, StatDem, IdCli | + `DescDem`, `IdCollect`, `MotifRejet` | Besoin décrit par le client ; collection choisie à l'analyse ; motif de rejet communiqué |
| `NOTE` | ContenuNote, DateNote, TypeNote | + `NoteSatisf` (1 à 5) | Le mémoire parle de note de satisfaction 1 à 5 mais la table n'avait pas la colonne ; `DateNote` en `DATETIME` |
| `ESTIMATION` | … | + `DateEstim` | Déterminer la dernière estimation |
| `COLLECTION.GrilleCollect` | texte 255 | petit JSON `{"tauxHoraire":38,"minimum":90}` | Permettre le calcul de l'estimation |
| `COMPTE_UTILISATEUR.StatutCmptUtil`, `EMPLOYE.EtatEmp`… | libres | contraintes `CHECK` sur les valeurs | Intégrité (statuts du dictionnaire) |

## Choix à valider avec Ménage KGD

* **Superficie en m²** (le mémoire laissait « m² ou pi² à préciser »).
* **Formule d'estimation** (`server/src/lib/pricing.js`) : heuristique de départ (surface/heure, temps par pièce et par salle de bain, coefficients d'état et de complexité). Le tarif final est toujours validé par la direction, comme dans le mémoire.
* **Collections et services de démonstration** (Émeraude, Rubis, Diamant, Saphir, Perle) et leurs tarifs : exemples, à remplacer.
* **Rendez-vous** : créé avec l'intervention et synchronisé avec son statut (À confirmer → Confirmé / Annulé).
* **Demande « Validée »** : fusionnée avec « Proposée » (choix de la collection et envoi de la proposition en une action), pour rester sur les 5 statuts du dictionnaire.
* **Démarrage d'une intervention par l'employé** : uniquement le jour prévu.
* **Portail client** : version de base (conformément à « développé progressivement »); le client peut confirmer un rendez-vous « À confirmer » ou annuler un rendez-vous « À confirmer » / « Confirmée » qui lui appartient.
* **Fuseau horaire** : `America/Toronto` pour les heures réelles de début et de fin (`APP_TIMEZONE`).

## Non couvert dans cette version

Notifications (courriel/SMS), facturation et paiement, export PDF, calendrier récurrent automatique, application hors ligne.

## Vérification avec le mémoire

La version fournie couvre l'authentification par rôle, les demandes et propositions, la planification avec détection des conflits, le suivi des interventions et la note de satisfaction. La confirmation et l'annulation des rendez-vous sont disponibles depuis le portail client; l'API vérifie que le rendez-vous appartient au client connecté, synchronise son statut avec l'intervention et journalise le changement.

Les différences du MPD à reporter dans le mémoire sont listées ci-dessus. Les notifications SMS/courriel, la facturation, le paiement en ligne et l'export PDF ne sont pas couverts par cette version. Le schéma SQL initialise la base en supprimant et recréant les tables existantes; sauvegarder toute base à conserver avant `npm run db:init`.

Les vérifications automatisées doivent être exécutées dans l'environnement cible. `npm test` couvre les fonctions métier pures, mais ne remplace pas les essais d'intégration avec MySQL, les trois profils et l'interface Flutter.
