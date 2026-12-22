// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get connectionFailed => 'Échec de la connexion';

  @override
  String get signingIn => 'Connexion à Home Assistant…';

  @override
  String get invalidUrl => 'URL non valide';

  @override
  String get couldNotUpdateDoorbell =>
      'Impossible de mettre à jour la sonnette';

  @override
  String get couldNotSaveActionSettings =>
      'Impossible d’enregistrer les réglages des actions';

  @override
  String get couldNotUpdateActions => 'Impossible de mettre à jour les actions';

  @override
  String get couldNotUpdateVideoSettings =>
      'Impossible de mettre à jour les réglages vidéo';

  @override
  String get couldNotRefreshDoorbells =>
      'Impossible d’actualiser les sonnettes';

  @override
  String get couldNotDisconnect => 'Impossible de se déconnecter';

  @override
  String get couldNotOpenCamera => 'Impossible d’ouvrir la caméra';

  @override
  String get couldNotSendTestRing => 'Impossible d’envoyer la sonnerie de test';

  @override
  String get refreshPreviews => 'Actualiser les aperçus';

  @override
  String get doorbells => 'Sonnettes';

  @override
  String get settings => 'Réglages';

  @override
  String get cancel => 'Annuler';

  @override
  String get connectIntro =>
      'Connectez Home Assistant pour recevoir des appels avec vidéo en direct quand quelqu’un sonne.';

  @override
  String get couldNotConnect => 'Connexion impossible';

  @override
  String get onYourNetwork => 'Sur votre réseau';

  @override
  String get lookingForHomeAssistant => 'Recherche de Home Assistant…';

  @override
  String get notAtHome => 'Pas à la maison ? Saisissez votre URL ci-dessous.';

  @override
  String get enterUrl => 'Saisir une URL';

  @override
  String get signIn => 'Se connecter';

  @override
  String get settingUpCalls => 'Configuration des appels…';

  @override
  String get callsPaused => 'Appels en pause';

  @override
  String get allowNotifications => 'Autoriser les notifications';

  @override
  String get allowNotificationsMessage =>
      'Nécessaire pour faire sonner ce téléphone quand quelqu’un est à la porte.';

  @override
  String get seeWhoIsAtTheDoor => 'Voir qui est à la porte';

  @override
  String get snapshotPermissionMessage =>
      'Autorisez les notifications pour recevoir une image de la caméra quand la sonnette retentit.';

  @override
  String get allowFullScreenCalls => 'Autoriser les appels en plein écran';

  @override
  String get fullScreenMessage =>
      'Nécessaire pour afficher l’appel sur l’écran de verrouillage.';

  @override
  String get callRegistrationFailed => 'Échec de l’inscription aux appels';

  @override
  String get registeringForCalls => 'Inscription aux appels…';

  @override
  String get waitingForPush =>
      'En attente de l’inscription aux notifications push.';

  @override
  String get noDoorbellsFound => 'Aucune sonnette trouvée';

  @override
  String get noDoorbellsOn => 'Aucune sonnette activée';

  @override
  String get pullToSearchAgain =>
      'Tirez vers le bas pour chercher à nouveau dans Home Assistant';

  @override
  String get turnOneOn => 'Activez-en une dans les Réglages pour la tester ici';

  @override
  String get viewLive => 'Voir en direct';

  @override
  String get testRing => 'Sonnerie de test';

  @override
  String get sending => 'Envoi…';

  @override
  String get loadingPreview => 'Chargement de l’aperçu…';

  @override
  String get previewUnavailable => 'Aperçu indisponible';

  @override
  String get defaultIcon => 'Par défaut';

  @override
  String get save => 'Enregistrer';

  @override
  String get searchActions => 'Rechercher un nom ou un ID d’entité';

  @override
  String get noActionEntities =>
      'Aucune entité serrure, volet, lumière, interrupteur, bouton, script ou automatisation trouvée dans Home Assistant. Tirez vers le bas sur l’écran d’accueil pour actualiser.';

  @override
  String get noMatchingEntities => 'Aucune entité correspondante';

  @override
  String get onAllDoorbells => 'Sur toutes les sonnettes';

  @override
  String get notFoundInHa => 'Introuvable dans Home Assistant';

  @override
  String get additionalCallActions => 'Autres actions d’appel';

  @override
  String get chooseIcon => 'Choisir une icône';

  @override
  String get enableOrDisable => 'Activer ou désactiver';

  @override
  String get notFoundInHaInline => 'introuvable dans Home Assistant';

  @override
  String get alsoOnAllDoorbells => 'aussi sur toutes les sonnettes';

  @override
  String get allowOnLockScreen => 'Autoriser sur l’écran de verrouillage';

  @override
  String get allowOnLockScreenSubtitle =>
      'Sinon, le téléphone doit d’abord être déverrouillé. S’applique à toutes les sonnettes.';

  @override
  String get addAction => 'Ajouter une action';

  @override
  String get disconnectTitle => 'Déconnecter Home Assistant ?';

  @override
  String get disconnectMessage =>
      'Cela supprime de Home Assistant les abonnements aux sonnettes et l’inscription Mobile App de ce téléphone, et révoque sa session. L’automatisation partagée reste active pour les autres téléphones.';

  @override
  String get disconnect => 'Déconnecter';

  @override
  String get cleanupFailedTitle => 'Impossible de nettoyer Home Assistant';

  @override
  String get disconnectThisPhone => 'Déconnecter ce téléphone';

  @override
  String get syncWithHa => 'Synchroniser avec Home Assistant';

  @override
  String get doorbellsSynced => 'Sonnettes synchronisées avec Home Assistant';

  @override
  String get tapRefreshToScan =>
      'Touchez Actualiser pour chercher à nouveau dans Home Assistant';

  @override
  String get chooseDoorbells =>
      'Choisissez les sonnettes qui font sonner ce téléphone.';

  @override
  String get actionsForAllDoorbells => 'Actions pour toutes les sonnettes';

  @override
  String get allDoorbells => 'Toutes les sonnettes';

  @override
  String get tapDoorbellToEdit =>
      'Touchez une sonnette pour modifier ses actions d’appel.';

  @override
  String get followMotion => 'Suivre le mouvement';

  @override
  String get followMotionSubtitle =>
      'Garde les mouvements proches dans le cadre quand la vidéo remplit l’écran.';

  @override
  String get ringtone => 'Sonnerie';

  @override
  String get ringtoneHelp =>
      'Ouvre les réglages Android. Modifiez Son pour choisir la sonnerie, ou choisissez Silencieux pour vibrer uniquement.';

  @override
  String get notifications => 'Notifications';

  @override
  String get fullScreenLockScreenCalls =>
      'Appels en plein écran sur l’écran de verrouillage';

  @override
  String get snapshotNotifications => 'Notifications avec image';

  @override
  String get microphoneForTalkback => 'Micro pour parler';

  @override
  String get connectedTo => 'Connecté à';

  @override
  String get openHomeAssistant => 'Ouvrir Home Assistant';

  @override
  String get disconnecting => 'Déconnexion…';

  @override
  String get allowed => 'Autorisé';

  @override
  String get notAllowed => 'Non autorisé · touchez pour autoriser';

  @override
  String ringIn(int seconds) {
    return 'Sonne dans $seconds s';
  }

  @override
  String previewUpdatedAt(String time) {
    return 'Mis à jour à $time';
  }

  @override
  String previewRefreshFailed(String time) {
    return 'Échec de l’actualisation · Dernière mise à jour à $time';
  }

  @override
  String iconFor(String name) {
    return 'Icône pour $name';
  }

  @override
  String actionsFor(String name) {
    return 'Actions pour $name';
  }

  @override
  String selectedCount(int count) {
    return 'Sélectionnées ($count)';
  }

  @override
  String cleanupFailedMessage(String error) {
    return '$error\n\nVous pouvez quand même déconnecter ce téléphone localement. Si Home Assistant fonctionne encore, supprimez-y l’intégration Mobile App de ce téléphone.';
  }

  @override
  String ringThisPhoneFor(String name) {
    return 'Faire sonner ce téléphone pour $name';
  }
}
