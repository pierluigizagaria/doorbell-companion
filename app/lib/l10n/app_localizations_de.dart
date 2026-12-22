// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get connectionFailed => 'Verbindung fehlgeschlagen';

  @override
  String get signingIn => 'Anmeldung bei Home Assistant…';

  @override
  String get invalidUrl => 'Ungültige URL';

  @override
  String get couldNotUpdateDoorbell =>
      'Türklingel konnte nicht aktualisiert werden';

  @override
  String get couldNotSaveActionSettings =>
      'Aktionseinstellungen konnten nicht gespeichert werden';

  @override
  String get couldNotUpdateActions =>
      'Aktionen konnten nicht aktualisiert werden';

  @override
  String get couldNotUpdateVideoSettings =>
      'Videoeinstellungen konnten nicht aktualisiert werden';

  @override
  String get couldNotRefreshDoorbells =>
      'Türklingeln konnten nicht aktualisiert werden';

  @override
  String get couldNotDisconnect => 'Verbindung konnte nicht getrennt werden';

  @override
  String get couldNotOpenCamera => 'Kamera konnte nicht geöffnet werden';

  @override
  String get couldNotSendTestRing =>
      'Testklingeln konnte nicht gesendet werden';

  @override
  String get refreshPreviews => 'Vorschauen aktualisieren';

  @override
  String get doorbells => 'Türklingeln';

  @override
  String get settings => 'Einstellungen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get connectIntro =>
      'Verbinde Home Assistant, um Anrufe mit Live-Video zu erhalten, wenn jemand klingelt.';

  @override
  String get couldNotConnect => 'Verbindung nicht möglich';

  @override
  String get onYourNetwork => 'In deinem Netzwerk';

  @override
  String get lookingForHomeAssistant => 'Suche nach Home Assistant…';

  @override
  String get notAtHome => 'Nicht zu Hause? Gib unten deine URL ein.';

  @override
  String get enterUrl => 'URL eingeben';

  @override
  String get signIn => 'Anmelden';

  @override
  String get settingUpCalls => 'Anrufe werden eingerichtet…';

  @override
  String get callsPaused => 'Anrufe pausiert';

  @override
  String get allowNotifications => 'Benachrichtigungen erlauben';

  @override
  String get allowNotificationsMessage =>
      'Nötig, damit dieses Telefon klingelt, wenn jemand an der Tür ist.';

  @override
  String get seeWhoIsAtTheDoor => 'Sieh, wer an der Tür ist';

  @override
  String get snapshotPermissionMessage =>
      'Erlaube Benachrichtigungen, um ein Kamerabild zu erhalten, wenn es klingelt.';

  @override
  String get allowFullScreenCalls => 'Vollbildanrufe erlauben';

  @override
  String get fullScreenMessage =>
      'Nötig, um den Anruf über dem Sperrbildschirm anzuzeigen.';

  @override
  String get callRegistrationFailed =>
      'Registrierung für Anrufe fehlgeschlagen';

  @override
  String get registeringForCalls => 'Registrierung für Anrufe…';

  @override
  String get waitingForPush => 'Warte auf Push-Registrierung.';

  @override
  String get noDoorbellsFound => 'Keine Türklingeln gefunden';

  @override
  String get noDoorbellsOn => 'Keine Türklingel eingeschaltet';

  @override
  String get pullToSearchAgain =>
      'Nach unten ziehen, um Home Assistant erneut zu durchsuchen';

  @override
  String get turnOneOn =>
      'Schalte eine in den Einstellungen ein, um sie hier zu testen';

  @override
  String get viewLive => 'Live ansehen';

  @override
  String get testRing => 'Testklingeln';

  @override
  String get sending => 'Wird gesendet…';

  @override
  String get loadingPreview => 'Vorschau wird geladen…';

  @override
  String get previewUnavailable => 'Vorschau nicht verfügbar';

  @override
  String get defaultIcon => 'Standard';

  @override
  String get save => 'Speichern';

  @override
  String get searchActions => 'Name oder Entitäts-ID suchen';

  @override
  String get noActionEntities =>
      'Keine Schloss-, Abdeckungs-, Licht-, Schalter-, Taster-, Skript- oder Automatisierungsentitäten in Home Assistant gefunden. Ziehe auf dem Startbildschirm nach unten, um zu aktualisieren.';

  @override
  String get noMatchingEntities => 'Keine passenden Entitäten';

  @override
  String get onAllDoorbells => 'Auf allen Türklingeln';

  @override
  String get notFoundInHa => 'In Home Assistant nicht gefunden';

  @override
  String get additionalCallActions => 'Weitere Anrufaktionen';

  @override
  String get chooseIcon => 'Symbol wählen';

  @override
  String get enableOrDisable => 'Ein- oder ausschalten';

  @override
  String get notFoundInHaInline => 'in Home Assistant nicht gefunden';

  @override
  String get alsoOnAllDoorbells => 'auch auf allen Türklingeln';

  @override
  String get allowOnLockScreen => 'Auf dem Sperrbildschirm erlauben';

  @override
  String get allowOnLockScreenSubtitle =>
      'Sonst muss das Telefon erst entsperrt werden. Gilt für jede Türklingel.';

  @override
  String get addAction => 'Aktion hinzufügen';

  @override
  String get disconnectTitle => 'Verbindung zu Home Assistant trennen?';

  @override
  String get disconnectMessage =>
      'Dadurch werden die Türklingel-Abos und die Mobile-App-Registrierung dieses Telefons aus Home Assistant entfernt und seine Anmeldesitzung widerrufen. Die gemeinsame Automatisierung bleibt für andere Telefone aktiv.';

  @override
  String get disconnect => 'Trennen';

  @override
  String get cleanupFailedTitle =>
      'Home Assistant konnte nicht bereinigt werden';

  @override
  String get disconnectThisPhone => 'Nur dieses Telefon trennen';

  @override
  String get syncWithHa => 'Mit Home Assistant synchronisieren';

  @override
  String get doorbellsSynced => 'Türklingeln mit Home Assistant synchronisiert';

  @override
  String get tapRefreshToScan =>
      'Tippe auf Aktualisieren, um Home Assistant erneut zu durchsuchen';

  @override
  String get chooseDoorbells =>
      'Wähle, welche Türklingeln dieses Telefon klingeln lassen.';

  @override
  String get actionsForAllDoorbells => 'Aktionen für alle Türklingeln';

  @override
  String get allDoorbells => 'Alle Türklingeln';

  @override
  String get tapDoorbellToEdit =>
      'Tippe auf eine Türklingel, um ihre Anrufaktionen zu bearbeiten.';

  @override
  String get followMotion => 'Bewegung folgen';

  @override
  String get followMotionSubtitle =>
      'Hält nahe Bewegungen im Bild, wenn das Video den Bildschirm füllt.';

  @override
  String get ringtone => 'Klingelton';

  @override
  String get ringtoneHelp =>
      'Öffnet die Android-Einstellungen. Ändere den Ton, um den Klingelton zu wählen, oder wähle Lautlos, um nur zu vibrieren.';

  @override
  String get notifications => 'Benachrichtigungen';

  @override
  String get fullScreenLockScreenCalls =>
      'Vollbildanrufe auf dem Sperrbildschirm';

  @override
  String get snapshotNotifications => 'Benachrichtigungen mit Kamerabild';

  @override
  String get microphoneForTalkback => 'Mikrofon zum Sprechen';

  @override
  String get connectedTo => 'Verbunden mit';

  @override
  String get openHomeAssistant => 'Home Assistant öffnen';

  @override
  String get disconnecting => 'Wird getrennt…';

  @override
  String get allowed => 'Erlaubt';

  @override
  String get notAllowed => 'Nicht erlaubt · zum Erlauben tippen';

  @override
  String ringIn(int seconds) {
    return 'Klingelt in $seconds s';
  }

  @override
  String previewUpdatedAt(String time) {
    return 'Aktualisiert um $time';
  }

  @override
  String previewRefreshFailed(String time) {
    return 'Aktualisierung fehlgeschlagen · Zuletzt aktualisiert um $time';
  }

  @override
  String iconFor(String name) {
    return 'Symbol für $name';
  }

  @override
  String actionsFor(String name) {
    return 'Aktionen für $name';
  }

  @override
  String selectedCount(int count) {
    return 'Ausgewählt ($count)';
  }

  @override
  String cleanupFailedMessage(String error) {
    return '$error\n\nDu kannst dieses Telefon trotzdem lokal trennen. Wenn Home Assistant noch läuft, entferne dort die Mobile-App-Integration dieses Telefons.';
  }

  @override
  String ringThisPhoneFor(String name) {
    return 'Dieses Telefon für $name klingeln lassen';
  }
}
