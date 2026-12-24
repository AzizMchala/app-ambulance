// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'NAJD\'ALERTE';

  @override
  String get commonRetry => 'Réessayer';

  @override
  String get commonCancel => 'Annuler';

  @override
  String get commonClose => 'Fermer';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String get commonDelete => 'Supprimer';

  @override
  String get commonEdit => 'Modifier';

  @override
  String get commonAdd => 'Ajouter';

  @override
  String get commonNotProvided => 'Non renseigné';

  @override
  String get errorNetwork =>
      'Pas de connexion au serveur. Vérifiez votre réseau.';

  @override
  String get errorTimeout => 'Le serveur met trop de temps à répondre.';

  @override
  String get errorUnauthenticated =>
      'Votre session a expiré. Reconnectez-vous.';

  @override
  String get errorForbidden => 'Vous n\'avez pas accès à cette ressource.';

  @override
  String get errorNotFound => 'Élément introuvable.';

  @override
  String get errorValidation => 'Certaines informations sont invalides.';

  @override
  String get errorServer =>
      'Le serveur a rencontré une erreur. Réessayez dans un instant.';

  @override
  String get errorUnexpected => 'Une erreur inattendue est survenue.';

  @override
  String get authLoginTitle => 'Connexion';

  @override
  String get authLoginSubtitle =>
      'Accédez à votre passeport médical d\'urgence.';

  @override
  String get authEmail => 'Adresse e-mail';

  @override
  String get authPassword => 'Mot de passe';

  @override
  String get authPhone => 'Téléphone';

  @override
  String get authPhoneOptional => 'Téléphone (facultatif)';

  @override
  String get authLoginAction => 'Se connecter';

  @override
  String get authNoAccount => 'Pas encore de compte ?';

  @override
  String get authCreateAccount => 'Créer un compte';

  @override
  String get authRegisterTitle => 'Créer un compte';

  @override
  String get authRegisterSubtitle =>
      'Préparez vos informations vitales pour les secours.';

  @override
  String get authFullName => 'Nom complet';

  @override
  String get authRegisterAction => 'Créer mon compte';

  @override
  String get authHaveAccount => 'Déjà inscrit ?';

  @override
  String get authInvalidCredentials => 'E-mail ou mot de passe incorrect.';

  @override
  String get authEmailTaken => 'Cette adresse e-mail est déjà utilisée.';

  @override
  String get authEmailInvalid => 'Adresse e-mail invalide.';

  @override
  String get authPasswordTooShort => '8 caractères minimum.';

  @override
  String get authPasswordHintInitial =>
      '12+ caractères ou quelques mots simples fonctionnent bien.';

  @override
  String authPasswordTooShortCount(int count) {
    return 'Trop court ($count/8 caractères minimum).';
  }

  @override
  String get authPasswordCommonPattern =>
      'Motif courant. La longueur bat les symboles.';

  @override
  String get authPasswordWeakAddMore =>
      'Faible. Ajoutez encore un mot ou des caractères.';

  @override
  String get authPasswordFair => 'Correct. Un peu plus long pour être optimal.';

  @override
  String get authPasswordStrong =>
      'Robuste. La longueur protège votre dossier.';

  @override
  String get authCreatingAccount => 'Création du compte…';

  @override
  String get authAccountCreated => 'Compte créé';

  @override
  String get authFieldRequired => 'Champ obligatoire.';

  @override
  String get authLogout => 'Se déconnecter';

  @override
  String get authLogoutTitle => 'Se déconnecter ?';

  @override
  String get authLogoutBody =>
      'Vous devrez vous reconnecter pour modifier votre dossier médical.';

  @override
  String get authLogoutConfirm => 'Déconnexion';

  @override
  String profileGreeting(String name) {
    return 'Bonjour $name';
  }

  @override
  String get profileTitle => 'Profil patient';

  @override
  String get profileSubtitle =>
      'Carte d\'identité médicale et contacts d\'urgence.';

  @override
  String get profileCardTitle => 'CARTE D\'IDENTITÉ MÉDICALE';

  @override
  String get profileCardReady => 'Dossier prêt';

  @override
  String get profileCardIncomplete => 'À compléter';

  @override
  String profileCompletionLabel(int percent) {
    return 'Dossier complété à $percent %';
  }

  @override
  String get profileCompletionHint =>
      'Renseignez votre groupe sanguin, vos allergies et au moins un contact principal.';

  @override
  String get profileTabMedical => 'Dossier médical';

  @override
  String profileTabContacts(int count) {
    return 'Contacts ($count)';
  }

  @override
  String get profileSectionIdentity => 'Identité & Coordonnées';

  @override
  String get profileSectionAddress => 'Adresse de résidence';

  @override
  String get profileSectionMedical => 'Informations cliniques vitales';

  @override
  String get profileSectionAccount => 'Session';

  @override
  String get profileFullName => 'Nom complet';

  @override
  String get profileEmail => 'Adresse e-mail';

  @override
  String get profilePhone => 'Téléphone';

  @override
  String get profileDateOfBirth => 'Date de naissance';

  @override
  String profileAgeYears(int years) {
    return '$years ans';
  }

  @override
  String get profileGender => 'Genre';

  @override
  String get profileGenderFemale => 'Femme';

  @override
  String get profileGenderMale => 'Homme';

  @override
  String get profileGenderOther => 'Autre';

  @override
  String get profileAddress => 'Adresse';

  @override
  String get profileCity => 'Ville';

  @override
  String get profileBloodType => 'Groupe sanguin';

  @override
  String get profileBloodTypeUnknown => 'Non défini';

  @override
  String get profileAllergies => 'Allergies connues';

  @override
  String get profileAllergiesEmpty => 'Aucune allergie signalée';

  @override
  String get profileMedicalNotes => 'Notes médicales & traitements';

  @override
  String get profileMedicalNotesEmpty =>
      'Aucune note particulière pour les secours';

  @override
  String profileUpdatedAt(String when) {
    return 'Mis à jour $when';
  }

  @override
  String get profileEditAction => 'Modifier mon profil';

  @override
  String get profileEditTitle => 'Modifier le dossier médical';

  @override
  String get profileEditSubtitle =>
      'Ces informations s\'affichent immédiatement sur votre carte d\'urgence.';

  @override
  String get profileSaveSuccess => 'Profil médical enregistré.';

  @override
  String get profileSelectDate => 'Choisir une date';

  @override
  String get profileClearDate => 'Effacer la date';

  @override
  String get profileContactsTitle => 'Contacts d\'urgence';

  @override
  String get profileContactsSubtitle =>
      'Personnes prévenues en priorité lors d\'une alerte.';

  @override
  String get profileContactsEmptyTitle => 'Aucun contact d\'urgence';

  @override
  String get profileContactsEmptyBody =>
      'Ajoutez un proche de confiance à contacter immédiatement en cas d\'urgence.';

  @override
  String get profileAddContact => 'Ajouter un contact';

  @override
  String get profileEditContact => 'Modifier le contact';

  @override
  String get profileContactName => 'Nom complet du contact';

  @override
  String get profileContactRelationship =>
      'Lien de parenté (ex. Mère, Conjoint)';

  @override
  String get profileContactPhone => 'Numéro de téléphone';

  @override
  String get profileContactPrimaryToggle => 'Définir comme contact principal';

  @override
  String get profileContactPrimaryHint =>
      'Un seul contact principal est actif à la fois.';

  @override
  String get profilePrimaryContactBadge => 'Contact principal';

  @override
  String get profileSetAsPrimary => 'Définir comme principal';

  @override
  String get profileContactSaved => 'Contact d\'urgence enregistré.';

  @override
  String get profileContactPrimaryUpdated => 'Contact principal mis à jour.';

  @override
  String get profileContactDeleted => 'Contact supprimé.';

  @override
  String get profileDeleteContactTitle => 'Supprimer ce contact ?';

  @override
  String profileDeleteContactBody(String name) {
    return '$name ne figurera plus dans vos contacts d\'urgence.';
  }

  @override
  String get profileAllergyAlertPrefix => 'Allergies';

  @override
  String get profileQuickCallSamu => 'Appeler le 190 (SAMU)';

  @override
  String get relativeNow => 'à l\'instant';

  @override
  String relativeMinutes(int n) {
    return 'il y a $n min';
  }

  @override
  String relativeHours(int n) {
    return 'il y a $n h';
  }

  @override
  String relativeAt(String date) {
    return 'le $date';
  }
}
