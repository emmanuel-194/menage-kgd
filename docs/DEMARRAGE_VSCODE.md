# Démarrer Ménage KGD dans VS Code

## Prérequis

- VS Code avec les extensions **Flutter** et **Dart**.
- Node.js 18 ou plus récent.
- MySQL 8.0.16 ou plus récent, démarré localement.
- Flutter 3.24 ou plus récent.

Ouvrir dans VS Code le dossier racine `Menage-KGD/em`.

## 1. Préparer MySQL et l'API

Dans le terminal intégré de VS Code, depuis le dossier racine du projet :

```powershell
cd server
Copy-Item .env.example .env
```

Ouvrir `server/.env` dans VS Code et renseigner l'utilisateur et le mot de passe MySQL. Remplacer `JWT_SECRET=` par une chaîne aléatoire d'au moins 32 caractères. Pour en générer une dans PowerShell :

```powershell
node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"
```

Installer les dépendances :

```powershell
npm ci
```

Sur une **base de développement neuve** uniquement, créer les tables puis les données de démonstration :

```powershell
npm run db:init
npm run db:seed
```

`npm run db:init` supprime les tables existantes de `menage_kgd` avant de les recréer. Ne l'exécuter que sur une base vide ou sauvegardée. Ensuite, lancer les tests et l'API :

```powershell
npm test
npm run dev
```

Laisser ce terminal ouvert. L'API doit répondre sur `http://localhost:3000`; son contrôle de santé est `http://localhost:3000/api/health`.

## 2. Préparer et lancer Flutter Web

Ouvrir un second terminal intégré, à la racine du projet :

```powershell
cd app
flutter create . --platforms=web,android,ios
flutter pub get
flutter analyze
flutter run -d chrome --dart-define=API_URL=http://localhost:3000/api
```

La commande `flutter create` génère les dossiers de plateforme qui ne sont pas inclus dans l'archive. Pour lancer sur un émulateur Android, utiliser `http://10.0.2.2:3000/api` comme `API_URL` :

```powershell
flutter run -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:3000/api
```

## 3. Comptes de démonstration

Le seed fournit les comptes suivants; le mot de passe de démonstration est `Kgd@2026!` :

| Profil | Courriel |
|---|---|
| Direction | `madorant@menagekgd.test` ou `katarina@menagekgd.test` |
| Employé | `aminata@menagekgd.test` |
| Client | `sophie@exemple.test` |

Ces données sont fictives et réservées au développement.

## 4. Parcours manuel de vérification

1. Se connecter comme client, créer une demande et vérifier qu'elle apparaît dans **Demandes**.
2. Se connecter comme direction, traiter la demande, saisir l'estimation et envoyer une proposition.
3. Revenir comme client et accepter la proposition.
4. Comme direction, planifier la demande acceptée avec un employé. Revenir comme client, confirmer le rendez-vous depuis **Rendez-vous** et vérifier le statut après actualisation.
5. Créer une seconde intervention sur un créneau qui chevauche la première avec le même employé. La direction doit recevoir un conflit bloquant.
6. Comme client, annuler un rendez-vous encore à confirmer ou confirmé. Vérifier que l'intervention et le rendez-vous passent à l'état annulé.
7. Pour le parcours positif, planifier un autre rendez-vous puis, comme employé affecté, démarrer et terminer l'intervention le jour prévu.
8. Comme client, noter l'intervention terminée. Vérifier la note dans le tableau de bord de la direction.
9. Vérifier les limites d'accès : l'employé ne doit voir que ses interventions; le client ne doit voir ou modifier que ses propres demandes et rendez-vous.
