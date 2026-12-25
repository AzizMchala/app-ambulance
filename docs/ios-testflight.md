# Mettre l'application sur TestFlight

1. **Serveur** : l'API doit répondre en HTTPS sur une adresse publique. iOS refuse le HTTP, et `localhost` n'existe pas pour l'iPhone.
   Sur le serveur, `backend/.env` contient au minimum `POSTGRES_PASSWORD`, `JWT_SECRET`, `DEFAULT_ADMIN_PASSWORD`,
   `NODE_ENV=production` et `TRUST_PROXY=1` (derrière Nginx).
   Lancer `docker compose -f docker-compose.prod.yml up -d --build`, puis faire pointer Nginx vers `127.0.0.1:8098`.
2. **Apple** : créer l'identifiant `com.urgencesmedicales.urgencesMedicales`, puis la fiche de l'application dans App Store Connect.
3. **Codemagic** : relier le dépôt et créer le groupe de variables `najd_ios` :

   | Variable | Valeur |
   |---|---|
   | `API_BASE_URL` | adresse HTTPS de l'API |
   | `APP_STORE_APPLE_ID` | numéro de l'application dans App Store Connect |
   | `MAPTILER_KEY` | clé de carte (secrète) |
   | `GOOGLE_SERVER_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID` | facultatif ; sans identifiant iOS, le bouton Google est masqué sur iPhone |

4. Lancer le workflow **iOS vers TestFlight**, puis ajouter les testeurs internes dans App Store Connect.
5. Installer TestFlight sur l'iPhone et ouvrir l'invitation.

L'iPhone n'a pas de capteur de lumière accessible aux applications : la luminosité automatique du pass QR (E4) n'y est donc pas active.
