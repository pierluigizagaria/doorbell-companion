// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get connectionFailed => 'Connessione non riuscita';

  @override
  String get signingIn => 'Accesso a Home Assistant…';

  @override
  String get invalidUrl => 'URL non valido';

  @override
  String get couldNotUpdateDoorbell => 'Impossibile aggiornare il campanello';

  @override
  String get couldNotSaveActionSettings =>
      'Impossibile salvare le impostazioni delle azioni';

  @override
  String get couldNotUpdateActions => 'Impossibile aggiornare le azioni';

  @override
  String get couldNotUpdateVideoSettings =>
      'Impossibile aggiornare le impostazioni video';

  @override
  String get couldNotRefreshDoorbells => 'Impossibile aggiornare i campanelli';

  @override
  String get couldNotDisconnect => 'Impossibile disconnettersi';

  @override
  String get couldNotOpenCamera => 'Impossibile aprire la telecamera';

  @override
  String get couldNotSendTestRing => 'Impossibile inviare lo squillo di prova';

  @override
  String get refreshPreviews => 'Aggiorna anteprime';

  @override
  String get doorbells => 'Campanelli';

  @override
  String get settings => 'Impostazioni';

  @override
  String get cancel => 'Annulla';

  @override
  String get connectIntro =>
      'Collega Home Assistant per ricevere chiamate con video in diretta quando qualcuno suona.';

  @override
  String get couldNotConnect => 'Impossibile connettersi';

  @override
  String get onYourNetwork => 'Sulla tua rete';

  @override
  String get lookingForHomeAssistant => 'Ricerca di Home Assistant…';

  @override
  String get notAtHome => 'Non sei a casa? Inserisci l\'URL qui sotto.';

  @override
  String get enterUrl => 'Inserisci un URL';

  @override
  String get signIn => 'Accedi';

  @override
  String get settingUpCalls => 'Configurazione delle chiamate…';

  @override
  String get callsPaused => 'Chiamate in pausa';

  @override
  String get allowNotifications => 'Consenti le notifiche';

  @override
  String get allowNotificationsMessage =>
      'Servono per far squillare questo telefono quando qualcuno è alla porta.';

  @override
  String get seeWhoIsAtTheDoor => 'Guarda chi c\'è alla porta';

  @override
  String get snapshotPermissionMessage =>
      'Consenti le notifiche per ricevere un\'immagine della telecamera quando suona il campanello.';

  @override
  String get allowFullScreenCalls => 'Consenti le chiamate a schermo intero';

  @override
  String get fullScreenMessage =>
      'Servono per mostrare la chiamata sopra la schermata di blocco.';

  @override
  String get callRegistrationFailed =>
      'Registrazione per le chiamate non riuscita';

  @override
  String get registeringForCalls => 'Registrazione per le chiamate…';

  @override
  String get waitingForPush =>
      'In attesa della registrazione per le notifiche push.';

  @override
  String get noDoorbellsFound => 'Nessun campanello trovato';

  @override
  String get noDoorbellsOn => 'Nessun campanello attivo';

  @override
  String get pullToSearchAgain =>
      'Trascina in basso per cercare di nuovo in Home Assistant';

  @override
  String get turnOneOn => 'Attivane uno nelle Impostazioni per provarlo qui';

  @override
  String get viewLive => 'Guarda in diretta';

  @override
  String get testRing => 'Squillo di prova';

  @override
  String get sending => 'Invio…';

  @override
  String get loadingPreview => 'Caricamento anteprima…';

  @override
  String get previewUnavailable => 'Anteprima non disponibile';

  @override
  String get defaultIcon => 'Predefinita';

  @override
  String get save => 'Salva';

  @override
  String get searchActions => 'Cerca nome o ID entità';

  @override
  String get noActionEntities =>
      'Nessuna entità di tipo serratura, copertura, luce, interruttore, pulsante, script o automazione trovata in Home Assistant. Trascina in basso nella schermata principale per aggiornare.';

  @override
  String get noMatchingEntities => 'Nessuna entità corrispondente';

  @override
  String get onAllDoorbells => 'Su tutti i campanelli';

  @override
  String get notFoundInHa => 'Non trovata in Home Assistant';

  @override
  String get additionalCallActions => 'Altre azioni di chiamata';

  @override
  String get chooseIcon => 'Scegli icona';

  @override
  String get enableOrDisable => 'Attiva o disattiva';

  @override
  String get notFoundInHaInline => 'non trovata in Home Assistant';

  @override
  String get alsoOnAllDoorbells => 'anche su tutti i campanelli';

  @override
  String get allowOnLockScreen => 'Consenti dalla schermata di blocco';

  @override
  String get allowOnLockScreenSubtitle =>
      'Altrimenti bisogna prima sbloccare il telefono. Vale per tutti i campanelli.';

  @override
  String get addAction => 'Aggiungi azione';

  @override
  String get disconnectTitle => 'Disconnettere Home Assistant?';

  @override
  String get disconnectMessage =>
      'Rimuove da Home Assistant le iscrizioni ai campanelli e la registrazione Mobile App di questo telefono e ne revoca la sessione. L’automazione condivisa resta attiva per gli altri telefoni.';

  @override
  String get disconnect => 'Disconnetti';

  @override
  String get cleanupFailedTitle => 'Impossibile ripulire Home Assistant';

  @override
  String get disconnectThisPhone => 'Disconnetti questo telefono';

  @override
  String get syncWithHa => 'Sincronizza con Home Assistant';

  @override
  String get doorbellsSynced => 'Campanelli sincronizzati con Home Assistant';

  @override
  String get tapRefreshToScan =>
      'Tocca aggiorna per cercare di nuovo in Home Assistant';

  @override
  String get chooseDoorbells =>
      'Scegli quali campanelli fanno squillare questo telefono.';

  @override
  String get actionsForAllDoorbells => 'Azioni per tutti i campanelli';

  @override
  String get allDoorbells => 'Tutti i campanelli';

  @override
  String get tapDoorbellToEdit =>
      'Tocca un campanello per modificarne le azioni di chiamata.';

  @override
  String get followMotion => 'Segui il movimento';

  @override
  String get followMotionSubtitle =>
      'Mantiene inquadrato il movimento vicino quando il video riempie lo schermo.';

  @override
  String get ringtone => 'Suoneria';

  @override
  String get ringtoneHelp =>
      'Apre le impostazioni di Android. Cambia Suono per scegliere la suoneria, oppure scegli Silenzioso per la sola vibrazione.';

  @override
  String get notifications => 'Notifiche';

  @override
  String get fullScreenLockScreenCalls =>
      'Chiamate a schermo intero sulla schermata di blocco';

  @override
  String get snapshotNotifications => 'Notifiche con immagine';

  @override
  String get microphoneForTalkback => 'Microfono per parlare';

  @override
  String get connectedTo => 'Connesso a';

  @override
  String get openHomeAssistant => 'Apri Home Assistant';

  @override
  String get disconnecting => 'Disconnessione…';

  @override
  String get allowed => 'Consentito';

  @override
  String get notAllowed => 'Non consentito · tocca per consentire';

  @override
  String ringIn(int seconds) {
    return 'Squilla tra $seconds s';
  }

  @override
  String previewUpdatedAt(String time) {
    return 'Aggiornata alle $time';
  }

  @override
  String previewRefreshFailed(String time) {
    return 'Aggiornamento non riuscito · Ultimo aggiornamento alle $time';
  }

  @override
  String iconFor(String name) {
    return 'Icona per $name';
  }

  @override
  String actionsFor(String name) {
    return 'Azioni per $name';
  }

  @override
  String selectedCount(int count) {
    return 'Selezionate ($count)';
  }

  @override
  String cleanupFailedMessage(String error) {
    return '$error\n\nPuoi comunque disconnettere solo questo telefono. Se Home Assistant è ancora attivo, rimuovi da lì l’integrazione Mobile App di questo telefono.';
  }

  @override
  String ringThisPhoneFor(String name) {
    return 'Fai squillare questo telefono per $name';
  }
}
