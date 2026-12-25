# Flotte et missions

## Couverture des gouvernorats

La migration `003` ajoute les 24 gouvernorats et un secteur facultatif pour les anciens véhicules. L’administrateur choisit le secteur à la création et peut le modifier hors mission. La carte représente les secteurs de rattachement, sans suivi GPS. Chaque compteur inclut les ambulances non archivées disponibles avec un agent affecté. Une zone sans couverture apparaît en orange. Une mission peut temporairement faire passer une zone à zéro.

La sélection sur la carte filtre le parc. Le filtre Disponibles exclut aussi les véhicules sans agent. La recherche accepte une plaque, un secteur, un nom de véhicule ou une équipe. Les positions des points sont indicatives et correspondent à l’intérieur des polygones. Les données de simulation restent locales, hors des migrations.

Fond adapté de [geoBoundaries TUN ADM1](https://www.geoboundaries.org/api/current/gbOpen/TUN/ADM1/), © OpenStreetMap contributors et Wambacher, sous licence ODbL 1.0. Voir `mobile/assets/maps/LICENSE.txt`.

## Utilisation

Ouvrir l'onglet **Ambulances** de l'espace équipe. Un compte RESPONDER gère le dispatch. Seuls un compte ADMIN et les RESPONDER inscrits dans `fleet_admins` gèrent le parc et les professionnels. L’inscription publique reste réservée aux patients. L'administrateur crée les comptes PARAMEDIC. Dans **Équipe**, créer leur profil, l’approuver puis choisir l’ambulancier sur la fiche du véhicule. Les agents accèdent uniquement à leur profil, au véhicule qui leur est confié et à sa mission en cours.

Accepter un SOS dans la file existante. Dans **Flotte**, ouvrir un véhicule disponible avec agent puis **Affecter à un SOS**. Un départ passe le SOS en cours. La dernière étape termine le SOS et libère le véhicule. Annuler la mission libère le véhicule et rend le SOS réaffectable. Le planning reste informatif.

Les listes se rafraîchissent toutes les 15 secondes. Les heures du planning se saisissent dans le fuseau local du navigateur ou du téléphone et sont conservées en UTC. La boussole indique un cap à plat. La simulation n'existe que dans une version de développement.

## Statistiques

Dans **Flotte → Statistiques**, l’hôpital compare les trois véhicules non archivés les plus sollicités sur les 30 dernières minutes, une heure, 24 heures, 7 jours ou 30 jours. Touchez le nom d’une ambulance sous la courbe pour l’isoler, puis **Comparer** pour revenir aux courbes. **Choisir une ambulance** donne accès aux autres véhicules si la flotte en compte plus de trois. Survolez le graphique ou faites glisser le doigt pour lire les cumuls à un instant donné.

**Temps affecté** indique en heures le temps d’affectation compris dans la période, y compris la partie écoulée d’une mission en cours. Une demi-heure s’affiche sous la forme « 0,50 h ». **Nombre de missions** compte une intervention à sa clôture, même si elle avait commencé avant la période. Les deux calculs excluent les annulations.

## Intégration

La migration `003_hopitaux_et_e3_flotte.sql` crée le parc. Les identifiants reprennent ceux des utilisateurs et SOS. Le site est fixé à 1. Le statut ASSIGNED des véhicules correspond au statut occupé du cahier. Le compte applicatif doit pouvoir modifier le schéma au démarrage. Les données de démonstration et les droits administratifs locaux ne font pas partie de la migration.

- `GET /api/fleet` renvoie les collections autorisées pour la session.
- `POST /api/fleet/{action}` renvoie l’identifiant confirmé. Les actions sont vehicle, archive, assign, availability, equipment, deleteEquipment, slot, deleteSlot, profile, approve, archiveProfile, reserve et advance.
- Les modifications utilisent id et version. Pour reserve envoyer l’id et la version du véhicule et sosId. Pour advance envoyer l’id et la version de la mission et status.
- La transaction verrouille le site avant les commandes, y compris les affectations et créneaux. Deux index uniques empêchent une double mission active. Le verrou du site privilégie la cohérence pour un hôpital unique et limite le débit.
- Le serveur utilise le JWT existant. Un client ne peut pas fixer le site, l’auteur ni l’état occupé. L’édition directe en SQL contourne les règles du service.

## Recette reproductible

Lancer `flutter test` depuis `mobile/` et `npm test` depuis `backend/` : le contrat de la flotte est vérifié sur une base PostgreSQL temporaire.

Vérifier sur téléphone la présence physique du capteur, la rotation à plat, la fréquence, la pause, la reprise et la sortie. Consigner modèle, version, mesures et captures avant validation physique. La simulation et les tests mathématiques ne constituent pas cette preuve.
`flutter run -t lib/fleet_demo.dart` ouvre une simulation administrateur en mémoire, sans API et sans jeton. Elle est réinitialisée à chaque lancement.
