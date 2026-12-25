# Contrat API

Base : `/api`. JSON UTF-8, dates ISO 8601 en UTC. Toutes les routes, sauf la connexion, l'inscription,
la réinitialisation du mot de passe et le triage vocal, exigent `Authorization: Bearer <jeton>`. Collection Postman : `backend/postman.json`.

## Erreurs (format unique)

```json
{ "status": 409, "code": "SOS_ALREADY_ACTIVE", "message": "Vous avez déjà une demande SOS en cours.",
  "path": "/api/sos", "timestamp": "2026-11-25T22:28:00Z",
  "fields": { "address": "Required" }, "details": { "activeRequestId": 7 } }
```

| HTTP | code | Quand |
|---|---|---|
| 400 | `VALIDATION_FAILED` | champs invalides (`fields` : champ → règle) |
| 400 | `INVALID_PARAMETER`, `MALFORMED_REQUEST` | paramètre ou corps illisible |
| 401 | `UNAUTHENTICATED`, `INVALID_CREDENTIALS` | jeton absent / invalide / expiré ; mauvais identifiants |
| 403 | `FORBIDDEN` | rôle insuffisant |
| 404 | `SOS_NOT_FOUND` | demande inexistante **ou appartenant à un autre patient** |
| 409 | `SOS_ALREADY_ACTIVE` | une demande est déjà en cours (`details.activeRequestId`) |
| 409 | `INVALID_STATUS_TRANSITION`, `CONCURRENT_UPDATE` | transition interdite ; modification simultanée |
| 409 | `EMAIL_TAKEN` | inscription avec un e-mail existant |
| 500 | `INTERNAL_ERROR` | erreur imprévue (aucun détail technique renvoyé) |

## Authentification (partagée)

| Méthode | Chemin | Corps → Réponse |
|---|---|---|
| POST | `/api/auth/register` | `{fullName, email, password(8+)}` → **201** `{accessToken, tokenType, expiresAt, user}` |
| POST | `/api/auth/login` | `{email, password}` → **200** même réponse |
| POST | `/api/auth/google` | `{idToken}` → **200** même réponse |
| POST | `/api/auth/forgot-password`, `/api/auth/reset-password` | code par e-mail, puis nouveau mot de passe |
| POST | `/api/auth/biometric/enroll`, `/api/auth/biometric/login` | activer, puis se connecter (`DELETE …/enroll` : désactiver) |
| GET | `/api/auth/me` | → `{id, fullName, email, role}` |

## SOS — patient (rôle PATIENT)

| Méthode | Chemin | Description |
|---|---|---|
| POST | `/api/sos` | Créer. **201** + `Location`, ou **200** si `clientRequestId` déjà reçu (idempotence) |
| GET | `/api/sos?page=0&size=20` | Mes demandes, plus récentes d'abord (`size` ≤ 50) |
| GET | `/api/sos/available-ambulances` | Ambulances disponibles de l’hôpital, spécialités de l’équipe et matériel opérationnel |
| GET | `/api/sos/{id}` | Détail |
| GET | `/api/sos/{id}/status` | Statut léger pour le suivi : `{id, status, decisionMessage, updatedAt}` |
| GET | `/api/sos/{id}/history` | Changements de statut, du plus ancien au plus récent |
| POST | `/api/sos/{id}/cancel` | Annuler (seulement si `PENDING`) |

La consultation des ambulances ne transmet aucune position du patient. Le champ `governorate`
indique le secteur de rattachement. Chaque véhicule listé a un ambulancier approuvé.
Les spécialités décrivent les autres membres de l'équipe. La liste peut être vide ou évoluer
entre deux lectures. L'hôpital reste responsable de l'affectation après réception du SOS.

```json
[{
  "label": "Unité Nord", "governorate": "Bizerte", "bodyStyle": "VAN", "vehicleType": "MEDICALIZED",
  "specialties": [{"name": "Infirmier", "quantity": 1}],
  "equipment": [{"name": "Masque", "quantity": 3}]
}]
```

Création :

```json
{ "clientRequestId": "3f2b8c1e-…", "locationSource": "GPS",
  "latitude": 36.80651, "longitude": 10.18152, "locationAccuracy": 12.5,
  "locationCapturedAt": "2026-11-25T22:27:50Z", "address": "2e étage (facultatif)" }
```

Règles : `GPS` / `LAST_KNOWN` → latitude, longitude et `locationCapturedAt` obligatoires ;
`MANUAL` → `address` (5 à 255 caractères) obligatoire, pas de coordonnées.

Réponse `SosResponse` :

```json
{ "id": 1, "latitude": null, "longitude": null, "address": "12 rue de Marseille, Tunis",
  "locationSource": "MANUAL", "locationAccuracy": null, "locationCapturedAt": null,
  "status": "PENDING", "decisionMessage": null,
  "createdAt": "2026-11-25T22:28:00Z", "updatedAt": "2026-11-25T22:28:00Z" }
```

Page : `{ "items": [...], "page": 0, "size": 20, "totalElements": 1, "totalPages": 1 }`.

Historique : `[{ "id": 1, "sosRequestId": 1, "oldStatus": null, "newStatus": "PENDING", "description": "…", "createdAt": "…" }]`.

## SOS — espace hôpital (rôle RESPONDER)

| Méthode | Chemin | Description |
|---|---|---|
| GET | `/api/responder/sos?status=PENDING&status=ACCEPTED` | File (par défaut : demandes actives) ; actives : plus anciennes d'abord ; clôturées : plus récentes d'abord |
| GET | `/api/responder/sos/{id}` | Détail : `{ request: SosResponse, patientId, patientName }` |
| GET | `/api/responder/sos/{id}/history` | Changements de statut |
| PATCH | `/api/responder/sos/{id}/status` | `{status, message}` — un refus (`REJECTED`) exige un message |

## Statuts et transitions

```
PENDING ─► ACCEPTED ─► IN_PROGRESS ─► COMPLETED
   │           ├────────────────────► COMPLETED
   │           └─► CANCELLED
   ├─► REJECTED
   └─► CANCELLED (patient ou secours)
```

Un client qui reçoit un statut inconnu l'affiche comme « Statut non reconnu » au lieu de le deviner.

## Profil, contacts et triage (E1)

| Méthode | Chemin | Rôle |
|---|---|---|
| GET, PUT | `/api/profile` | PATIENT |
| POST | `/api/profile/avatar` (multipart `avatar`) | PATIENT |
| GET, POST | `/api/emergency-contacts` | PATIENT |
| PUT, DELETE | `/api/emergency-contacts/{id}` | PATIENT |
| POST | `/api/triage/voice` | tous, invité compris |
| GET | `/api/triage`, `/api/triage/{id}` | ses propres triages |
| GET, POST | `/api/admin/staff` | ADMIN |
| PATCH | `/api/admin/staff/{id}/status` | ADMIN |

## Ambulances et missions (E3)

| Méthode | Chemin | Rôle |
|---|---|---|
| GET | `/api/ambulances`, `/api/missions` | RESPONDER, PARAMEDIC, ADMIN |
| GET | `/api/fleet` | instantané du parc, limité au véhicule de l'ambulancier |
| GET | `/api/fleet/history/{clé QR}` | historique d'un véhicule |
| POST | `/api/fleet/{action}` | voir [Flotte](ambulance-fleet.md) |

## Rendez-vous et notifications (E4)

| Méthode | Chemin | Rôle |
|---|---|---|
| GET | `/api/hospitals`, `/api/hospitals/{id}/slots?department=&date=` | connecté |
| GET, POST | `/api/appointments` | PATIENT |
| GET, PUT | `/api/appointments/{id}` | PATIENT |
| POST | `/api/appointments/{id}/cancel`, `/{id}/modifications` | PATIENT |
| GET | `/api/appointments/modifications` | PATIENT |
| GET | `/api/responder/appointments`, `/statistics`, `/modifications` | RESPONDER |
| POST | `/api/responder/appointments/{id}/decision`, `/{id}/check-in`, `/verify-qr`, `/modifications/{id}/review` | RESPONDER |
| PUT | `/api/responder/appointments/hospitals/{id}/schedule` | RESPONDER |
| GET | `/api/responder/appointments/hospitals/{id}/blocked-slots` | RESPONDER |
| POST, DELETE | `/api/responder/appointments/hospitals/blocked-slots[/{id}]` | RESPONDER |
| GET, POST | `/api/notifications`, `/unread-count`, `/{id}/read`, `/read-all` | connecté |

## Rappels (E5)

| Méthode | Chemin |
|---|---|
| GET, POST | `/api/reminders` |
| PUT, DELETE | `/api/reminders/{id}` |
| POST | `/api/reminders/{id}/confirm-intake`, `/api/reminders/{id}/snooze` |

## Équipage et rapports (E6)

| Méthode | Chemin |
|---|---|
| GET, POST | `/api/crew-members` |
| GET | `/api/crew-members/unassigned`, `/api/crew-members/ambulances` |
| GET, PUT, DELETE | `/api/crew-members/{id}` |
| GET, POST | `/api/ambulances/{id}/crew` (`DELETE …/crew/{memberId}`) |
| GET, POST | `/api/reports` |
| GET | `/api/reports/pending-missions`, `/api/reports/mission/{missionId}` |
| GET, PUT, DELETE | `/api/reports/{id}` |
| POST | `/api/reports/{id}/submit` |
