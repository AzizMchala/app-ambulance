# Architecture

```
Flutter  ──HTTPS/JSON + JWT──►  API Node.js (Express 5)  ──Sequelize / SQL──►  PostgreSQL 17
```

L'application ne parle jamais directement à la base. Aucun secret serveur n'est présent dans Flutter.

## Application Flutter

```
mobile/lib/
  main.dart          initialisation
  app/               application, routeur principal, redirection par rôle
  core/              configuration, erreurs, réseau (Dio), services, design system (theme/), marque (brand/)
  l10n/              textes français (ARB)
  features/
    auth/ profile/ triage/                E1   compte, profil, contacts, SOS 5 s, triage vocal
    sos/ sos_hospital/                    E2   demande, suivi, file de l'hôpital
    ambulance_fleet/                      E3   parc, missions, boussole
    appointments/ notifications/          E4   rendez-vous, pass QR, notifications
    reminders/                            E5   rappels, report par secousse
    crew_management/ intervention_reports/ E6  équipage, carte orientée, rapports
    admin/ staff/                              comptes du personnel, espace équipe
```

Le SOS de 5 secondes (E1) ouvre le SMS et la feuille d'appel, puis prévient l'hôpital (E2) avec la position.
Si l'envoi échoue, l'écran le dit et propose de réessayer : une alerte n'est « envoyée » qu'après la réponse du serveur.

### Décisions importantes

| Décision | Raison |
|---|---|
| Riverpod 3, providers d'injection (`sosRepositoryProvider`, `locationServiceProvider`) | Substitution simple en test et pour l'intégration (une ligne `overrideWithValue`). |
| Pas de Freezed / json_serializable | 4 objets JSON plats : la conversion manuelle (`SosJson`) évite une étape de génération de code pour toute l'équipe. Un champ manquant lève une erreur, jamais de demande à moitié lue. |
| Clé d'idempotence `clientRequestId` (UUID généré sur le téléphone) | Si la réponse se perd et que le patient réessaie, le serveur renvoie la demande existante au lieu d'en créer une deuxième. |
| Une seule demande active par patient | Évite les doublons sous stress ; le serveur répond `409 SOS_ALREADY_ACTIVE` avec l'id de la demande en cours. |
| Suivi par relecture (`/status` toutes les 15 s, au premier plan uniquement) | Simple et fiable ; remplaçable par FCM ou WebSocket sans toucher l'écran. |
| Jeton dans `flutter_secure_storage` | Keystore / Keychain, jamais SharedPreferences. |
| Journaux Dio : méthode, chemin, statut | Aucun corps ni en-tête : ni jeton, ni position, ni donnée médicale. |
| Pas de nouvel essai automatique des providers | Une erreur s'affiche ; le patient décide de réessayer. |

### Localisation (GPS)

1. Le service de localisation et l'autorisation sont **vérifiés** à l'ouverture, mais l'autorisation n'est **demandée**
   que lorsque le patient appuie sur « Autoriser » ou prépare une alerte.
2. Relevé haute précision avec délai de 15 s.
3. En cas d'échec, la dernière position connue est proposée, **toujours marquée « Position ancienne »** avec son âge,
   et n'est envoyée (en `LAST_KNOWN`) que si le patient coche « Envoyer quand même ».
   Un relevé dit « courant » mais vieux de plus de 2 min est aussi marqué ancien.
4. Sinon, adresse manuelle obligatoire (`MANUAL`). Aucune coordonnée n'est jamais inventée ;
   la carte n'est jamais centrée sur un lieu par défaut.
5. Retour des réglages système : nouvel essai automatique (écoute du cycle de vie de l'application).

### Envoi

Écran SOS → écran de vérification (carte, précision, source, adresse) → boîte de confirmation qui récapitule
exactement ce qui part → `POST /api/sos` → l'écran de suivi n'apparaît **qu'après la réponse du serveur**.
En cas d'échec réseau : message clair, nouvel essai possible (même clé d'idempotence), bouton « Appeler le 190 ».

### Design system

Corail `#EF533B`, charbon `#222222` et pêche, en-tête dégradé commun (`ModuleHeader`), typographie Instrument Sans.
Jetons : `AppSpace`, `AppRadius`, `AppMotion`, `context.colors`, `context.text`. Mode sombre fourni.
Les animations s'arrêtent si le système demande de les réduire.

## API Node.js

```
backend/
  server.js  app.js        démarrage, sécurité (helmet, limite des essais de connexion), routes, erreurs
  routes/                  une route par ressource, rôles vérifiés avec requireRole
  controllers/ services/   validation et règles métier
  models/                  modèles Sequelize
  db/migrations/           schéma SQL versionné, appliqué au démarrage
  tests/                   tests HTTP sur une vraie base PostgreSQL temporaire
```

- **Accès** : le patient est toujours celui du jeton. La demande d'un autre patient répond 404.
- **SOS** : une seule demande active par patient ; `clientRequestId` évite les doublons après une coupure réseau.
- **Ambulances et rendez-vous** : des transactions et des index uniques empêchent deux affectations ou deux réservations simultanées.
- **Mission** : son avancement fait évoluer le SOS du patient dans la même transaction.
- **Rapport** : verrouillé après sa soumission.
- **Journaux** : méthode, chemin et statut, sans donnée médicale ni jeton.

## Tables

| Migration | Contenu |
|---|---|
| `001` | comptes, profils, contacts d'urgence, triages |
| `002` | demandes SOS et historique |
| `003` | hôpitaux, gouvernorats, flotte, missions |
| `004` | rendez-vous, créneaux bloqués, modifications, notifications |
| `005` | rappels de médicaments |
| `006` | équipage et rapports |

Une migration appliquée ne se modifie pas : ajouter le fichier suivant.
