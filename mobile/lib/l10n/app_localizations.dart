import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('fr')];

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'NAJD\'ALERTE'**
  String get appTitle;

  /// No description provided for @commonRetry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get commonRetry;

  /// No description provided for @commonCancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get commonClose;

  /// No description provided for @commonSave.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get commonEdit;

  /// No description provided for @commonAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get commonAdd;

  /// No description provided for @commonNotProvided.
  ///
  /// In fr, this message translates to:
  /// **'Non renseigné'**
  String get commonNotProvided;

  /// No description provided for @errorNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion au serveur. Vérifiez votre réseau.'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In fr, this message translates to:
  /// **'Le serveur met trop de temps à répondre.'**
  String get errorTimeout;

  /// No description provided for @errorUnauthenticated.
  ///
  /// In fr, this message translates to:
  /// **'Votre session a expiré. Reconnectez-vous.'**
  String get errorUnauthenticated;

  /// No description provided for @errorForbidden.
  ///
  /// In fr, this message translates to:
  /// **'Vous n\'avez pas accès à cette ressource.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In fr, this message translates to:
  /// **'Élément introuvable.'**
  String get errorNotFound;

  /// No description provided for @errorValidation.
  ///
  /// In fr, this message translates to:
  /// **'Certaines informations sont invalides.'**
  String get errorValidation;

  /// No description provided for @errorServer.
  ///
  /// In fr, this message translates to:
  /// **'Le serveur a rencontré une erreur. Réessayez dans un instant.'**
  String get errorServer;

  /// No description provided for @errorUnexpected.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur inattendue est survenue.'**
  String get errorUnexpected;

  /// No description provided for @authLoginTitle.
  ///
  /// In fr, this message translates to:
  /// **'Connexion'**
  String get authLoginTitle;

  /// No description provided for @authLoginSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Accédez à votre passeport médical d\'urgence.'**
  String get authLoginSubtitle;

  /// No description provided for @authEmail.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get authPassword;

  /// No description provided for @authPhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get authPhone;

  /// No description provided for @authPhoneOptional.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone (facultatif)'**
  String get authPhoneOptional;

  /// No description provided for @authLoginAction.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get authLoginAction;

  /// No description provided for @authNoAccount.
  ///
  /// In fr, this message translates to:
  /// **'Pas encore de compte ?'**
  String get authNoAccount;

  /// No description provided for @authCreateAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get authCreateAccount;

  /// No description provided for @authRegisterTitle.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get authRegisterTitle;

  /// No description provided for @authRegisterSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Préparez vos informations vitales pour les secours.'**
  String get authRegisterSubtitle;

  /// No description provided for @authFullName.
  ///
  /// In fr, this message translates to:
  /// **'Nom complet'**
  String get authFullName;

  /// No description provided for @authRegisterAction.
  ///
  /// In fr, this message translates to:
  /// **'Créer mon compte'**
  String get authRegisterAction;

  /// No description provided for @authHaveAccount.
  ///
  /// In fr, this message translates to:
  /// **'Déjà inscrit ?'**
  String get authHaveAccount;

  /// No description provided for @authInvalidCredentials.
  ///
  /// In fr, this message translates to:
  /// **'E-mail ou mot de passe incorrect.'**
  String get authInvalidCredentials;

  /// No description provided for @authEmailTaken.
  ///
  /// In fr, this message translates to:
  /// **'Cette adresse e-mail est déjà utilisée.'**
  String get authEmailTaken;

  /// No description provided for @authEmailInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail invalide.'**
  String get authEmailInvalid;

  /// No description provided for @authPasswordTooShort.
  ///
  /// In fr, this message translates to:
  /// **'8 caractères minimum.'**
  String get authPasswordTooShort;

  /// No description provided for @authPasswordHintInitial.
  ///
  /// In fr, this message translates to:
  /// **'12+ caractères ou quelques mots simples fonctionnent bien.'**
  String get authPasswordHintInitial;

  /// No description provided for @authPasswordTooShortCount.
  ///
  /// In fr, this message translates to:
  /// **'Trop court ({count}/8 caractères minimum).'**
  String authPasswordTooShortCount(int count);

  /// No description provided for @authPasswordCommonPattern.
  ///
  /// In fr, this message translates to:
  /// **'Motif courant. La longueur bat les symboles.'**
  String get authPasswordCommonPattern;

  /// No description provided for @authPasswordWeakAddMore.
  ///
  /// In fr, this message translates to:
  /// **'Faible. Ajoutez encore un mot ou des caractères.'**
  String get authPasswordWeakAddMore;

  /// No description provided for @authPasswordFair.
  ///
  /// In fr, this message translates to:
  /// **'Correct. Un peu plus long pour être optimal.'**
  String get authPasswordFair;

  /// No description provided for @authPasswordStrong.
  ///
  /// In fr, this message translates to:
  /// **'Robuste. La longueur protège votre dossier.'**
  String get authPasswordStrong;

  /// No description provided for @authCreatingAccount.
  ///
  /// In fr, this message translates to:
  /// **'Création du compte…'**
  String get authCreatingAccount;

  /// No description provided for @authAccountCreated.
  ///
  /// In fr, this message translates to:
  /// **'Compte créé'**
  String get authAccountCreated;

  /// No description provided for @authFieldRequired.
  ///
  /// In fr, this message translates to:
  /// **'Champ obligatoire.'**
  String get authFieldRequired;

  /// No description provided for @authLogout.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get authLogout;

  /// No description provided for @authLogoutTitle.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter ?'**
  String get authLogoutTitle;

  /// No description provided for @authLogoutBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous devrez vous reconnecter pour modifier votre dossier médical.'**
  String get authLogoutBody;

  /// No description provided for @authLogoutConfirm.
  ///
  /// In fr, this message translates to:
  /// **'Déconnexion'**
  String get authLogoutConfirm;

  /// No description provided for @profileGreeting.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour {name}'**
  String profileGreeting(String name);

  /// No description provided for @profileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Profil patient'**
  String get profileTitle;

  /// No description provided for @profileSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Carte d\'identité médicale et contacts d\'urgence.'**
  String get profileSubtitle;

  /// No description provided for @profileCardTitle.
  ///
  /// In fr, this message translates to:
  /// **'CARTE D\'IDENTITÉ MÉDICALE'**
  String get profileCardTitle;

  /// No description provided for @profileCardReady.
  ///
  /// In fr, this message translates to:
  /// **'Dossier prêt'**
  String get profileCardReady;

  /// No description provided for @profileCardIncomplete.
  ///
  /// In fr, this message translates to:
  /// **'À compléter'**
  String get profileCardIncomplete;

  /// No description provided for @profileCompletionLabel.
  ///
  /// In fr, this message translates to:
  /// **'Dossier complété à {percent} %'**
  String profileCompletionLabel(int percent);

  /// No description provided for @profileCompletionHint.
  ///
  /// In fr, this message translates to:
  /// **'Renseignez votre groupe sanguin, vos allergies et au moins un contact principal.'**
  String get profileCompletionHint;

  /// No description provided for @profileTabMedical.
  ///
  /// In fr, this message translates to:
  /// **'Dossier médical'**
  String get profileTabMedical;

  /// No description provided for @profileTabContacts.
  ///
  /// In fr, this message translates to:
  /// **'Contacts ({count})'**
  String profileTabContacts(int count);

  /// No description provided for @profileSectionIdentity.
  ///
  /// In fr, this message translates to:
  /// **'Identité & Coordonnées'**
  String get profileSectionIdentity;

  /// No description provided for @profileSectionAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse de résidence'**
  String get profileSectionAddress;

  /// No description provided for @profileSectionMedical.
  ///
  /// In fr, this message translates to:
  /// **'Informations cliniques vitales'**
  String get profileSectionMedical;

  /// No description provided for @profileSectionAccount.
  ///
  /// In fr, this message translates to:
  /// **'Session'**
  String get profileSectionAccount;

  /// No description provided for @profileFullName.
  ///
  /// In fr, this message translates to:
  /// **'Nom complet'**
  String get profileFullName;

  /// No description provided for @profileEmail.
  ///
  /// In fr, this message translates to:
  /// **'Adresse e-mail'**
  String get profileEmail;

  /// No description provided for @profilePhone.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone'**
  String get profilePhone;

  /// No description provided for @profileDateOfBirth.
  ///
  /// In fr, this message translates to:
  /// **'Date de naissance'**
  String get profileDateOfBirth;

  /// No description provided for @profileAgeYears.
  ///
  /// In fr, this message translates to:
  /// **'{years} ans'**
  String profileAgeYears(int years);

  /// No description provided for @profileGender.
  ///
  /// In fr, this message translates to:
  /// **'Genre'**
  String get profileGender;

  /// No description provided for @profileGenderFemale.
  ///
  /// In fr, this message translates to:
  /// **'Femme'**
  String get profileGenderFemale;

  /// No description provided for @profileGenderMale.
  ///
  /// In fr, this message translates to:
  /// **'Homme'**
  String get profileGenderMale;

  /// No description provided for @profileGenderOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre'**
  String get profileGenderOther;

  /// No description provided for @profileAddress.
  ///
  /// In fr, this message translates to:
  /// **'Adresse'**
  String get profileAddress;

  /// No description provided for @profileCity.
  ///
  /// In fr, this message translates to:
  /// **'Ville'**
  String get profileCity;

  /// No description provided for @profileBloodType.
  ///
  /// In fr, this message translates to:
  /// **'Groupe sanguin'**
  String get profileBloodType;

  /// No description provided for @profileBloodTypeUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Non défini'**
  String get profileBloodTypeUnknown;

  /// No description provided for @profileAllergies.
  ///
  /// In fr, this message translates to:
  /// **'Allergies connues'**
  String get profileAllergies;

  /// No description provided for @profileAllergiesEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune allergie signalée'**
  String get profileAllergiesEmpty;

  /// No description provided for @profileMedicalNotes.
  ///
  /// In fr, this message translates to:
  /// **'Notes médicales & traitements'**
  String get profileMedicalNotes;

  /// No description provided for @profileMedicalNotesEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune note particulière pour les secours'**
  String get profileMedicalNotesEmpty;

  /// No description provided for @profileUpdatedAt.
  ///
  /// In fr, this message translates to:
  /// **'Mis à jour {when}'**
  String profileUpdatedAt(String when);

  /// No description provided for @profileEditAction.
  ///
  /// In fr, this message translates to:
  /// **'Modifier mon profil'**
  String get profileEditAction;

  /// No description provided for @profileEditTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le dossier médical'**
  String get profileEditTitle;

  /// No description provided for @profileEditSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Ces informations s\'affichent immédiatement sur votre carte d\'urgence.'**
  String get profileEditSubtitle;

  /// No description provided for @profileSaveSuccess.
  ///
  /// In fr, this message translates to:
  /// **'Profil médical enregistré.'**
  String get profileSaveSuccess;

  /// No description provided for @profileSelectDate.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une date'**
  String get profileSelectDate;

  /// No description provided for @profileClearDate.
  ///
  /// In fr, this message translates to:
  /// **'Effacer la date'**
  String get profileClearDate;

  /// No description provided for @profileContactsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Contacts d\'urgence'**
  String get profileContactsTitle;

  /// No description provided for @profileContactsSubtitle.
  ///
  /// In fr, this message translates to:
  /// **'Personnes prévenues en priorité lors d\'une alerte.'**
  String get profileContactsSubtitle;

  /// No description provided for @profileContactsEmptyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aucun contact d\'urgence'**
  String get profileContactsEmptyTitle;

  /// No description provided for @profileContactsEmptyBody.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez un proche de confiance à contacter immédiatement en cas d\'urgence.'**
  String get profileContactsEmptyBody;

  /// No description provided for @profileAddContact.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un contact'**
  String get profileAddContact;

  /// No description provided for @profileEditContact.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le contact'**
  String get profileEditContact;

  /// No description provided for @profileContactName.
  ///
  /// In fr, this message translates to:
  /// **'Nom complet du contact'**
  String get profileContactName;

  /// No description provided for @profileContactRelationship.
  ///
  /// In fr, this message translates to:
  /// **'Lien de parenté (ex. Mère, Conjoint)'**
  String get profileContactRelationship;

  /// No description provided for @profileContactPhone.
  ///
  /// In fr, this message translates to:
  /// **'Numéro de téléphone'**
  String get profileContactPhone;

  /// No description provided for @profileContactPrimaryToggle.
  ///
  /// In fr, this message translates to:
  /// **'Définir comme contact principal'**
  String get profileContactPrimaryToggle;

  /// No description provided for @profileContactPrimaryHint.
  ///
  /// In fr, this message translates to:
  /// **'Un seul contact principal est actif à la fois.'**
  String get profileContactPrimaryHint;

  /// No description provided for @profilePrimaryContactBadge.
  ///
  /// In fr, this message translates to:
  /// **'Contact principal'**
  String get profilePrimaryContactBadge;

  /// No description provided for @profileSetAsPrimary.
  ///
  /// In fr, this message translates to:
  /// **'Définir comme principal'**
  String get profileSetAsPrimary;

  /// No description provided for @profileContactSaved.
  ///
  /// In fr, this message translates to:
  /// **'Contact d\'urgence enregistré.'**
  String get profileContactSaved;

  /// No description provided for @profileContactPrimaryUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Contact principal mis à jour.'**
  String get profileContactPrimaryUpdated;

  /// No description provided for @profileContactDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Contact supprimé.'**
  String get profileContactDeleted;

  /// No description provided for @profileDeleteContactTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce contact ?'**
  String get profileDeleteContactTitle;

  /// No description provided for @profileDeleteContactBody.
  ///
  /// In fr, this message translates to:
  /// **'{name} ne figurera plus dans vos contacts d\'urgence.'**
  String profileDeleteContactBody(String name);

  /// No description provided for @profileAllergyAlertPrefix.
  ///
  /// In fr, this message translates to:
  /// **'Allergies'**
  String get profileAllergyAlertPrefix;

  /// No description provided for @profileQuickCallSamu.
  ///
  /// In fr, this message translates to:
  /// **'Appeler le 190 (SAMU)'**
  String get profileQuickCallSamu;

  /// No description provided for @relativeNow.
  ///
  /// In fr, this message translates to:
  /// **'à l\'instant'**
  String get relativeNow;

  /// No description provided for @relativeMinutes.
  ///
  /// In fr, this message translates to:
  /// **'il y a {n} min'**
  String relativeMinutes(int n);

  /// No description provided for @relativeHours.
  ///
  /// In fr, this message translates to:
  /// **'il y a {n} h'**
  String relativeHours(int n);

  /// No description provided for @relativeAt.
  ///
  /// In fr, this message translates to:
  /// **'le {date}'**
  String relativeAt(String date);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
