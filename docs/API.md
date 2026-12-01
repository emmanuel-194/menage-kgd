# API REST — Ménage KGD

Base : `/api`. JSON UTF-8. Authentification : en-tête `Authorization: Bearer <jeton>` (sauf `/auth/login`, `/auth/inscription`, `/health`).
Erreurs : `{ "erreur": "message", "details": … }` — 400/422 validation, 401 non authentifié, 403 rôle insuffisant, 404 introuvable (aussi pour une ressource d'autrui), 409 conflit métier.

| Méthode & route | Rôles | Description |
|---|---|---|
| POST `/auth/login` `{email, motDePasse}` | — | Jeton + utilisateur (limité à 20 essais / 15 min) |
| POST `/auth/inscription` | — | Création d'un compte client |
| GET `/auth/me` · POST `/auth/mot-de-passe` | tous | Profil · changement de mot de passe |
| GET `/collections` | tous | Collections + services (grille tarifaire : admin seulement) |
| POST/PUT `/collections[/:id]` | admin | Gestion des collections |
| GET `/services` · POST/PUT/DELETE `/services[/:id]` | tous · admin | Services (suppression refusée si utilisé) |
| GET/POST/PUT `/clients[/:id]` | admin | Clients (`?q=&statut=`), fiche avec demandes et note moyenne |
| GET `/employes`, `/employes/moi`, `/employes/:id` · POST/PUT | admin · employé | Employés et comptes |
| GET/POST/DELETE `/employes/:id/disponibilites` | admin ou l'employé lui-même | Disponibilités |
| GET `/demandes` (`?statut=&q=&idCli=`) · GET `/demandes/:ref` | admin, client (les siennes) | Demandes |
| POST `/demandes` | admin (pour un client), client | Réception d'une demande → `Reçue` |
| POST `/demandes/:ref/estimation` | admin | Estimation préliminaire |
| POST `/demandes/:ref/rejeter` `{motif}` | admin | `Reçue → Rejetée` |
| POST `/demandes/:ref/proposer` `{idCollect, montantFinal}` | admin | `Reçue → Proposée` |
| POST `/demandes/:ref/repondre` `{decision: accepter\|refuser}` | client, admin | `Proposée → Acceptée / Refusée` |
| GET `/interventions` (`?from=&to=&statut=&idEmp=&idCollect=&refDem=`) | tous (selon la portée) | Planning ; l'employé ne voit que les siennes, le client que les siennes |
| POST `/interventions/verifier-conflits` | admin | `{conflits[], avertissements[], ok}` |
| POST `/interventions` | admin | Planifie (409 + détails si conflit) |
| GET/PUT `/interventions/:id` | tous / admin | Détail (notes, historique) / replanification |
| POST `/interventions/:id/statut` `{statut: Confirmée\|Annulée}` | admin | Confirmation / annulation |
| POST `/interventions/:id/repondre-rendezvous` `{decision: confirmer\|annuler}` | client (ses rendez-vous uniquement) | Confirmation ou annulation par le client; synchronise l'intervention et le rendez-vous et journalise le changement |
| POST `/interventions/:id/demarrer` · `/terminer` | employé affecté, admin | Heures réelles enregistrées |
| POST `/interventions/:id/notes` | selon le type | Observation (employé, admin), Note interne (admin), Satisfaction 1–5 (client, ou admin après appel) |
| GET `/dashboard` | admin | Indicateurs |
