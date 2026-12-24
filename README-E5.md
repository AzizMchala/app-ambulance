# NAJD E5 Rappels

Application autonome du module E5 (rappels de médicaments). Elle est séparée de NAJD'ALERTE : autre identifiant
Android (`com.urgencesmedicales.e5_rappels`), autre nom, icône sombre. Les deux applications peuvent être installées
sur le même téléphone.

- `backend/` : API Node.js / Express / MongoDB
- `mobile/` : application Flutter (Android)

## Lancer

Le serveur, dans un premier terminal (arrêt avec Ctrl+C) :

```powershell
cd backend
npm install
npm run dev:local
```

`backend/.env` est propre à ce PC. S'il manque, copier `.env.example` et changer `JWT_SECRET`.

L'application, téléphone branché en USB avec le débogage autorisé, dans un second terminal :

```powershell
adb reverse tcp:8082 tcp:8082
cd mobile
flutter run --dart-define-from-file=config/dev-device.json
```

Le serveur d'Elyes utilise aussi le port 8082 : ne pas lancer les deux en même temps.

## Vérifier

```powershell
cd backend; npm test
cd mobile; flutter analyze; flutter test
```

## Règles du module

- Un rappel = une heure. Matin et soir = deux rappels.
- Fréquence : tous les jours, ou certains jours de la semaine (`daysOfWeek`, 1 = lundi).
- Durée du traitement : continu, ou limité (`startDate` et `endDate`, dernier jour inclus, 365 jours maximum). Un
  traitement limité ne sonne plus après son dernier jour et passe à « Terminé ». L'historique reste visible.
- Les 28 derniers jours d'un traitement limité sont programmés date par date. Avant, une répétition est utilisée :
  il faut ouvrir l'application au moins une fois pendant ces 28 jours, ce que fait chaque confirmation de prise.
- Une prise n'est enregistrée que par le bouton « Confirmer la prise ». Le geste ne fait que reporter de 10 min.
- Le geste fonctionne application ouverte, quand une prise est attendue.
- Une prise confirmée moins de 4 h avant l'heure compte pour cette heure : la notification du jour ne sonne pas.
- Sans confirmation, une prise reste « À prendre » pendant 12 h.
- Confirmer ou reporter demande que le serveur réponde. Les notifications déjà programmées sonnent sans serveur.

## Intégrer dans NAJD'ALERTE

Le paquet Dart porte déjà le même nom (`urgences_medicales`) et les chemins sont les mêmes.

À copier tels quels :

- `backend/models/MedicationReminder.js`, `backend/controllers/reminderController.js`,
  `backend/routes/reminderRoutes.js`, `backend/tests/reminders_e5.test.js`
- `mobile/lib/features/reminders/` et `mobile/test/features/reminders/`

À modifier à la main dans le projet d'Elyes :

1. `backend/app.js` : `app.use('/api/reminders', require('./routes/reminderRoutes'));`
2. `mobile/pubspec.yaml` : `flutter_local_notifications`, `timezone`, `flutter_timezone`, `sensors_plus`.
3. `mobile/android/app/build.gradle.kts` : `compileSdk = 37`, `isCoreLibraryDesugaringEnabled` et `coreLibraryDesugaring(...)`.
4. `AndroidManifest.xml` : les permissions et les deux `receiver` marqués « E5 ».
5. `res/drawable/ic_stat_medication.xml` et `res/raw/keep.xml`.
6. `profile_screen.dart` : l'onglet Rappels affiche `const MedicationRemindersTab()`. Le test qui attend un onglet
   vide est à adapter, et l'ancien `medication_reminders_tab.dart` de démonstration ne doit pas être importé.
7. À la déconnexion, appeler `stopNotifications()` avant `logout()` (voir `mobile/lib/app/home_screen.dart`), sinon
   les rappels du patient déconnecté continuent de sonner.

À ne pas copier : `applicationId`, `app_name`, `colors.xml`, l'icône, la connexion et `lib/app/` de cette application.
