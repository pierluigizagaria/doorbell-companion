// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get connectionFailed => 'Verbinding mislukt';

  @override
  String get signingIn => 'Inloggen bij Home Assistant…';

  @override
  String get invalidUrl => 'Ongeldige URL';

  @override
  String get couldNotUpdateDoorbell => 'Kan de deurbel niet bijwerken';

  @override
  String get couldNotSaveActionSettings =>
      'Kan de actie-instellingen niet opslaan';

  @override
  String get couldNotUpdateActions => 'Kan de acties niet bijwerken';

  @override
  String get couldNotUpdateVideoSettings =>
      'Kan de video-instellingen niet bijwerken';

  @override
  String get couldNotRefreshDoorbells => 'Kan de deurbellen niet vernieuwen';

  @override
  String get couldNotDisconnect => 'Kan de verbinding niet verbreken';

  @override
  String get couldNotOpenCamera => 'Kan de camera niet openen';

  @override
  String get couldNotSendTestRing => 'Kan de testoproep niet versturen';

  @override
  String get refreshPreviews => 'Voorbeelden vernieuwen';

  @override
  String get doorbells => 'Deurbellen';

  @override
  String get settings => 'Instellingen';

  @override
  String get cancel => 'Annuleren';

  @override
  String get connectIntro =>
      'Verbind Home Assistant om oproepen met live video te krijgen als er iemand aanbelt.';

  @override
  String get couldNotConnect => 'Kan geen verbinding maken';

  @override
  String get onYourNetwork => 'Op je netwerk';

  @override
  String get lookingForHomeAssistant => 'Zoeken naar Home Assistant…';

  @override
  String get notAtHome => 'Niet thuis? Vul hieronder je URL in.';

  @override
  String get enterUrl => 'Vul een URL in';

  @override
  String get signIn => 'Inloggen';

  @override
  String get settingUpCalls => 'Oproepen instellen…';

  @override
  String get callsPaused => 'Oproepen gepauzeerd';

  @override
  String get allowNotifications => 'Meldingen toestaan';

  @override
  String get allowNotificationsMessage =>
      'Nodig om deze telefoon te laten overgaan als er iemand aan de deur is.';

  @override
  String get seeWhoIsAtTheDoor => 'Zie wie er aan de deur is';

  @override
  String get snapshotPermissionMessage =>
      'Sta meldingen toe om een camerabeeld te krijgen als de deurbel gaat.';

  @override
  String get allowFullScreenCalls => 'Oproepen op volledig scherm toestaan';

  @override
  String get fullScreenMessage =>
      'Nodig om de oproep over je vergrendelscherm te tonen.';

  @override
  String get callRegistrationFailed => 'Registratie voor oproepen mislukt';

  @override
  String get registeringForCalls => 'Registreren voor oproepen…';

  @override
  String get waitingForPush => 'Wachten op pushregistratie.';

  @override
  String get noDoorbellsFound => 'Geen deurbellen gevonden';

  @override
  String get noDoorbellsOn => 'Geen deurbellen ingeschakeld';

  @override
  String get pullToSearchAgain =>
      'Trek omlaag om opnieuw in Home Assistant te zoeken';

  @override
  String get turnOneOn =>
      'Schakel er een in bij Instellingen om hem hier te testen';

  @override
  String get viewLive => 'Live bekijken';

  @override
  String get testRing => 'Testoproep';

  @override
  String get sending => 'Versturen…';

  @override
  String get loadingPreview => 'Voorbeeld laden…';

  @override
  String get previewUnavailable => 'Voorbeeld niet beschikbaar';

  @override
  String get defaultIcon => 'Standaard';

  @override
  String get save => 'Opslaan';

  @override
  String get searchActions => 'Zoek op naam of entiteits-ID';

  @override
  String get noActionEntities =>
      'Geen slot-, afdekking-, lamp-, schakelaar-, knop-, script- of automatiseringsentiteiten gevonden in Home Assistant. Trek op het startscherm omlaag om te vernieuwen.';

  @override
  String get noMatchingEntities => 'Geen overeenkomende entiteiten';

  @override
  String get onAllDoorbells => 'Op alle deurbellen';

  @override
  String get notFoundInHa => 'Niet gevonden in Home Assistant';

  @override
  String get additionalCallActions => 'Extra oproepacties';

  @override
  String get chooseIcon => 'Kies pictogram';

  @override
  String get enableOrDisable => 'In- of uitschakelen';

  @override
  String get notFoundInHaInline => 'niet gevonden in Home Assistant';

  @override
  String get alsoOnAllDoorbells => 'ook op alle deurbellen';

  @override
  String get allowOnLockScreen => 'Toestaan op vergrendelscherm';

  @override
  String get allowOnLockScreenSubtitle =>
      'Anders moet de telefoon eerst ontgrendeld worden. Geldt voor elke deurbel.';

  @override
  String get addAction => 'Actie toevoegen';

  @override
  String get disconnectTitle => 'Verbinding met Home Assistant verbreken?';

  @override
  String get disconnectMessage =>
      'Dit verwijdert de deurbelabonnementen en Mobile App-registratie van deze telefoon uit Home Assistant en trekt de inlogsessie in. De gedeelde automatisering blijft actief voor andere telefoons.';

  @override
  String get disconnect => 'Verbinding verbreken';

  @override
  String get cleanupFailedTitle => 'Kan Home Assistant niet opschonen';

  @override
  String get disconnectThisPhone => 'Alleen deze telefoon loskoppelen';

  @override
  String get syncWithHa => 'Synchroniseren met Home Assistant';

  @override
  String get doorbellsSynced =>
      'Deurbellen gesynchroniseerd met Home Assistant';

  @override
  String get tapRefreshToScan =>
      'Tik op vernieuwen om Home Assistant opnieuw te doorzoeken';

  @override
  String get chooseDoorbells =>
      'Kies welke deurbellen deze telefoon laten overgaan.';

  @override
  String get actionsForAllDoorbells => 'Acties voor alle deurbellen';

  @override
  String get allDoorbells => 'Alle deurbellen';

  @override
  String get tapDoorbellToEdit =>
      'Tik op een deurbel om de oproepacties te wijzigen.';

  @override
  String get followMotion => 'Beweging volgen';

  @override
  String get followMotionSubtitle =>
      'Houd beweging dichtbij in beeld als de video het scherm vult.';

  @override
  String get ringtone => 'Beltoon';

  @override
  String get ringtoneHelp =>
      'Opent de Android-instellingen. Wijzig Geluid om de beltoon te kiezen, of kies Stil om alleen te trillen.';

  @override
  String get notifications => 'Meldingen';

  @override
  String get fullScreenLockScreenCalls =>
      'Oproepen op volledig scherm bij vergrendeling';

  @override
  String get snapshotNotifications => 'Meldingen met camerabeeld';

  @override
  String get microphoneForTalkback => 'Microfoon om terug te praten';

  @override
  String get connectedTo => 'Verbonden met';

  @override
  String get openHomeAssistant => 'Home Assistant openen';

  @override
  String get disconnecting => 'Verbinding verbreken…';

  @override
  String get allowed => 'Toegestaan';

  @override
  String get notAllowed => 'Niet toegestaan · tik om toe te staan';

  @override
  String ringIn(int seconds) {
    return 'Gaat over in $seconds s';
  }

  @override
  String previewUpdatedAt(String time) {
    return 'Bijgewerkt om $time';
  }

  @override
  String previewRefreshFailed(String time) {
    return 'Vernieuwen mislukt · Laatst bijgewerkt om $time';
  }

  @override
  String iconFor(String name) {
    return 'Pictogram voor $name';
  }

  @override
  String actionsFor(String name) {
    return 'Acties voor $name';
  }

  @override
  String selectedCount(int count) {
    return 'Geselecteerd ($count)';
  }

  @override
  String cleanupFailedMessage(String error) {
    return '$error\n\nJe kunt deze telefoon nog steeds lokaal loskoppelen. Als Home Assistant nog draait, verwijder daar dan de Mobile App-integratie van deze telefoon.';
  }

  @override
  String ringThisPhoneFor(String name) {
    return 'Deze telefoon laten overgaan voor $name';
  }
}
