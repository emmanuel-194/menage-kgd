# Ménage KGD — Application de gestion des prestations d'entretien

Application accompagnant le mémoire *« Étude de l'existant — Ménage KGD »*. Elle centralise les demandes, la planification, le suivi des interventions et la satisfaction client, avec trois espaces selon le rôle.

| Espace | Qui | Fonctions |
|---|---|---|
| **Direction** | Administrateurs (Madorant, Katarina) | Tableau de bord, demandes (estimation → proposition → décision), planning hebdomadaire avec détection de conflits, clients, employés et disponibilités, catalogue (collections, services, grilles) |
| **Employé** | Équipe terrain | Interventions du jour / à venir / terminées, coordonnées et carte du client, démarrer / terminer, observations, disponibilités |
| **Client** (portail, version de base) | Clients | Inscription, nouvelle demande, accepter / refuser la proposition, consulter et confirmer / annuler ses rendez-vous, note de satisfaction 1 à 5 |

## Architecture (celle du mémoire)

```
Flutter (web + mobile)  ──HTTPS/JSON + JWT──►  API Node.js / Express  ──►  MySQL 8
   app/                                         server/                    database/schema.sql
```

* **database/** — `schema.sql` : les 14 tables du MPD, clés étrangères, contraintes CHECK, index.
* **server/** — API REST : authentification JWT (bcrypt), contrôle d'accès par rôle, validation (zod), transactions, verrouillage des employés lors de la planification pour éviter les doubles réservations, historique des statuts.
* **app/** — application Flutter Material 3, responsive (barre latérale sur grand écran, tiroir sur mobile), thème clair/sombre, français (Québec).

Règles métier appliquées côté serveur (`server/src/lib/`, testées) :

* Demande : `Reçue → Rejetée` (motif obligatoire) ou `Reçue → Proposée → Acceptée / Refusée`.
* Intervention : `À confirmer → Confirmée → En cours → Terminée`, annulation possible avant le début. Chaque changement est journalisé (HISTOSTATUT) et le rendez-vous associé suit.
* Le client peut confirmer un rendez-vous « À confirmer » ou annuler un rendez-vous « À confirmer » / « Confirmée » qui lui appartient; l'API vérifie la propriété avant d'enregistrer le changement.
* Seule une demande **acceptée** peut être planifiée ; le service doit appartenir à la collection retenue.
* Conflits : double affectation et employé non actif = **bloquants** ; hors disponibilités déclarées = avertissement.
* Le client ne voit jamais l'estimation préliminaire, les notes internes ni la grille tarifaire.

## Démarrage

Prérequis : Node.js 18+, MySQL 8.0.16+, Flutter 3.24+.

```bash
# 1. Base de données et API
cd server
cp .env.example .env          # renseigner DB_USER / DB_PASSWORD et JWT_SECRET (32+ caractères)
npm install
npm run db:init               # crée la base menage_kgd (supprime et recrée les tables existantes)
npm run db:seed               # données de démonstration (développement seulement)
npm test                      # tests de la logique métier
npm run dev                   # API sur http://localhost:3000

# 2. Application
cd ../app
flutter create . --platforms=web,android,ios   # génère les dossiers de plateforme (sans écraser lib/ ni web/)
flutter pub get
flutter run -d chrome --dart-define=API_URL=http://localhost:3000/api
# émulateur Android : --dart-define=API_URL=http://10.0.2.2:3000/api
```

Comptes de démonstration (mot de passe `Kgd@2026!`) :

| Rôle | Courriel |
|---|---|
| Direction | `madorant@menagekgd.test`, `katarina@menagekgd.test` |
| Employé | `aminata@menagekgd.test` (a une intervention aujourd'hui) |
| Client | `sophie@exemple.test` |

Données fictives : noms, adresses, téléphones, services et tarifs sont des exemples à remplacer par ceux de Ménage KGD.

## Mise en production

* `NODE_ENV=production`, `JWT_SECRET` aléatoire, `CORS_ORIGINS` = domaine exact de l'application web, API derrière HTTPS.
* Utilisateur MySQL dédié avec droits limités à la base `menage_kgd`.
* Changer les mots de passe de démonstration ou ne pas lancer le seed.
* Compilation web : `flutter build web --dart-define=API_URL=https://api.exemple.ca/api`.

## À savoir

* Vérifications de cette livraison : voir `docs/RAPPORT_CONFORMITE.md`. `npm test` vérifie les règles métier pures; les parcours authentifiés complets nécessitent une base MySQL et une API configurées.
* `npm run db:init` supprime les tables de la base `menage_kgd` avant de les recréer. Ne l'exécuter que sur une base de développement vide ou sauvegardée.
* Écarts et ajouts par rapport au mémoire : voir `docs/ECARTS_MEMOIRE.md`.
* Documentation de l'API : `docs/API.md`.

## Design (v2)

Interface refaite aux couleurs de Ménage KGD (marine #071A33, bleu/vert du logo, titres serif Playfair Display).
- `app/lib/core/theme.dart` : palette `Kgd`, thème, polices (package `google_fonts`, **internet requis** à l'exécution pour charger les polices).
- `app/lib/widgets/common.dart` : composants de marque (HeroHeader, DateBlock, StatusSteps…).
- Mise à jour d'une installation existante : remplacer le dossier `app/lib`, `app/pubspec.yaml`, puis `flutter pub get` et `flutter analyze`.
