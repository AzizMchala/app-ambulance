# Ajouter ou faire évoluer un module

## API

1. Créer la migration suivante dans `backend/db/migrations/` (`007_….sql`).
2. Écrire le service, puis la route, et la brancher dans `backend/app.js`.
3. Protéger la route avec `requireAuth` et `requireRole(...)`. Lever `ApiError` pour toute erreur métier.
4. Ajouter un test dans `backend/tests/` : cas normal, mauvais rôle, données d'un autre utilisateur.

## Application

1. Créer `mobile/lib/features/<module>/` avec `domain/`, `data/` et `presentation/`.
2. Utiliser le client commun `dioProvider` et convertir les erreurs en `AppFailure`.
3. Déclarer les routes du module et les ajouter à `app/router/app_router.dart`, dans la liste du bon rôle.
4. Reprendre les composants de `core/theme/widgets.dart` : `ModuleHeader`, `AppCard`, `AppButton`, `StatusPill`, `AppFeedback`.

## À respecter

- Un statut affiché vient du serveur, jamais d'une supposition de l'application.
- Aucune donnée fictive hors de `test/` et de `npm run seed:demo`.
- Un capteur absent s'annonce comme absent.
- Aucune clé dans Git : `backend/.env` et `mobile/config/secrets.local.json` restent locaux.
