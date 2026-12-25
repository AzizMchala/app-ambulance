# NAJD'ALERTE

Application d'urgences médicales : le patient alerte, l'hôpital répond, l'ambulance part et l'équipe rend son rapport.

| Dossier | Contenu |
|---|---|
| `mobile/` | Application Flutter (Android, iOS) pour les patients, l'hôpital, les ambulanciers et l'administrateur |
| `backend/` | API REST Node.js / Express 5, PostgreSQL (Sequelize) |
| `docs/` | [Architecture](docs/architecture.md) · [Contrat API](docs/api-contract.md) · [Flotte](docs/ambulance-fleet.md) · [Ajouter un module](docs/integration.md) · [TestFlight](docs/ios-testflight.md) |

## Modules

| Module | Fonction | Capteur |
|---|---|---|
| E1 | Compte, profil médical, contacts, SOS 5 secondes, triage vocal | Proximité : masque la fiche médicale |
| E2 | Demande SOS à l'hôpital, suivi et historique | GPS : position de l'alerte |
| E3 | Parc d'ambulances, affectation, missions, statistiques | Magnétomètre : boussole |
| E4 | Rendez-vous, pass QR, planning, notifications | Lumière : luminosité du pass QR |
| E5 | Rappels de médicaments | Accéléromètre : secouer pour reporter |
| E6 | Équipage et rapport d'intervention | Gyroscope : carte orientée vers le patient |

## Démarrer

Prérequis : Node.js 20 ou plus, Flutter 3.50 ou plus.

```bash
cd backend
npm install
npm run dev:local      # API sur http://localhost:8082, PostgreSQL local inclus
npm run seed:demo      # facultatif, dans un autre terminal : comptes et données d'exemple
```

`seed:demo` écrit les comptes créés dans `backend/.data/demo.json` (non versionné).
Avec Docker : copier `backend/.env.example` en `backend/.env`, le remplir, puis `docker compose up --build` dans `backend/`.

```bash
cd mobile
flutter pub get
adb reverse tcp:8082 tcp:8082      # téléphone Android branché en USB
flutter run --dart-define-from-file=config/dev-device.json
```

Pour le fond de carte MapTiler, copier `config/secrets.example.json` en `config/secrets.local.json` et ajouter
`--dart-define-from-file=config/secrets.local.json`. Sans clé, la carte utilise OpenStreetMap.

## Rôles

| Rôle | Création | Espace |
|---|---|---|
| `PATIENT` | Inscription publique | SOS, historique, rendez-vous, rappels |
| `RESPONDER` | Par l'administrateur | SOS reçus, ambulances, rendez-vous, rapports |
| `PARAMEDIC` | Par l'administrateur | Son ambulance, son équipe, ses rapports |
| `ADMIN` | Au premier lancement (`DEFAULT_ADMIN_*`) | Comptes du personnel |

## Vérifier

```bash
cd backend && npm test
cd mobile && flutter analyze && flutter test
```
