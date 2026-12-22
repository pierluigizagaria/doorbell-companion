// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get connectionFailed => 'Connection failed';

  @override
  String get signingIn => 'Signing in to Home Assistant…';

  @override
  String get invalidUrl => 'Invalid URL';

  @override
  String get couldNotUpdateDoorbell => 'Could not update the doorbell';

  @override
  String get couldNotSaveActionSettings => 'Could not save the action settings';

  @override
  String get couldNotUpdateActions => 'Could not update the actions';

  @override
  String get couldNotUpdateVideoSettings => 'Could not update video settings';

  @override
  String get couldNotRefreshDoorbells => 'Could not refresh doorbells';

  @override
  String get couldNotDisconnect => 'Could not disconnect';

  @override
  String get couldNotOpenCamera => 'Could not open the camera';

  @override
  String get couldNotSendTestRing => 'Could not send the test ring';

  @override
  String get refreshPreviews => 'Refresh previews';

  @override
  String get doorbells => 'Doorbells';

  @override
  String get settings => 'Settings';

  @override
  String get cancel => 'Cancel';

  @override
  String get connectIntro =>
      'Connect Home Assistant to get incoming calls with live video when someone rings.';

  @override
  String get couldNotConnect => 'Could not connect';

  @override
  String get onYourNetwork => 'On your network';

  @override
  String get lookingForHomeAssistant => 'Looking for Home Assistant…';

  @override
  String get notAtHome => 'Not at home? Enter your URL below.';

  @override
  String get enterUrl => 'Enter a URL';

  @override
  String get signIn => 'Sign in';

  @override
  String get settingUpCalls => 'Setting up calls…';

  @override
  String get callsPaused => 'Calls paused';

  @override
  String get allowNotifications => 'Allow notifications';

  @override
  String get allowNotificationsMessage =>
      'Needed to ring this phone when someone is at the door.';

  @override
  String get seeWhoIsAtTheDoor => 'See who is at the door';

  @override
  String get snapshotPermissionMessage =>
      'Allow notifications to get a camera snapshot when the doorbell rings.';

  @override
  String get allowFullScreenCalls => 'Allow full-screen calls';

  @override
  String get fullScreenMessage =>
      'Needed to show the call over your lock screen.';

  @override
  String get callRegistrationFailed => 'Call registration failed';

  @override
  String get registeringForCalls => 'Registering for calls…';

  @override
  String get waitingForPush => 'Waiting for push registration.';

  @override
  String get noDoorbellsFound => 'No doorbells found';

  @override
  String get noDoorbellsOn => 'No doorbells turned on';

  @override
  String get pullToSearchAgain => 'Pull down to search Home Assistant again';

  @override
  String get turnOneOn => 'Turn one on in Settings to test it here';

  @override
  String get viewLive => 'View live';

  @override
  String get testRing => 'Test ring';

  @override
  String get sending => 'Sending…';

  @override
  String get loadingPreview => 'Loading preview…';

  @override
  String get previewUnavailable => 'Preview unavailable';

  @override
  String get defaultIcon => 'Default';

  @override
  String get save => 'Save';

  @override
  String get searchActions => 'Search name or entity ID';

  @override
  String get noActionEntities =>
      'No lock, cover, light, switch, button, script or automation entities found in Home Assistant. Pull down on the home screen to refresh.';

  @override
  String get noMatchingEntities => 'No matching entities';

  @override
  String get onAllDoorbells => 'On all doorbells';

  @override
  String get notFoundInHa => 'Not found in Home Assistant';

  @override
  String get additionalCallActions => 'Additional call actions';

  @override
  String get chooseIcon => 'Choose icon';

  @override
  String get enableOrDisable => 'Enable or disable';

  @override
  String get notFoundInHaInline => 'not found in Home Assistant';

  @override
  String get alsoOnAllDoorbells => 'also on all doorbells';

  @override
  String get allowOnLockScreen => 'Allow on lock screen';

  @override
  String get allowOnLockScreenSubtitle =>
      'Otherwise the phone must be unlocked first. Applies to every doorbell.';

  @override
  String get addAction => 'Add action';

  @override
  String get disconnectTitle => 'Disconnect Home Assistant?';

  @override
  String get disconnectMessage =>
      'This removes this phone’s doorbell subscriptions and Mobile App registration from Home Assistant and revokes its sign-in session. The shared automation stays active for other phones.';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get cleanupFailedTitle => 'Could not clean up Home Assistant';

  @override
  String get disconnectThisPhone => 'Disconnect this phone';

  @override
  String get syncWithHa => 'Sync with Home Assistant';

  @override
  String get doorbellsSynced => 'Doorbells synced with Home Assistant';

  @override
  String get tapRefreshToScan => 'Tap refresh to scan Home Assistant again';

  @override
  String get chooseDoorbells => 'Choose which doorbells ring this phone.';

  @override
  String get actionsForAllDoorbells => 'Actions for all doorbells';

  @override
  String get allDoorbells => 'All doorbells';

  @override
  String get tapDoorbellToEdit => 'Tap a doorbell to edit its call actions.';

  @override
  String get followMotion => 'Follow motion';

  @override
  String get followMotionSubtitle =>
      'Keep nearby movement in view when video fills the screen.';

  @override
  String get ringtone => 'Ringtone';

  @override
  String get ringtoneHelp =>
      'Opens Android settings. Change Sound to pick the ringtone, or choose Silent to only vibrate.';

  @override
  String get notifications => 'Notifications';

  @override
  String get fullScreenLockScreenCalls => 'Full-screen lock screen calls';

  @override
  String get snapshotNotifications => 'Snapshot notifications';

  @override
  String get microphoneForTalkback => 'Microphone for talkback';

  @override
  String get connectedTo => 'Connected to';

  @override
  String get openHomeAssistant => 'Open Home Assistant';

  @override
  String get disconnecting => 'Disconnecting…';

  @override
  String get allowed => 'Allowed';

  @override
  String get notAllowed => 'Not allowed · tap to allow';

  @override
  String ringIn(int seconds) {
    return 'Ring in ${seconds}s';
  }

  @override
  String previewUpdatedAt(String time) {
    return 'Updated at $time';
  }

  @override
  String previewRefreshFailed(String time) {
    return 'Refresh failed · Last updated at $time';
  }

  @override
  String iconFor(String name) {
    return 'Icon for $name';
  }

  @override
  String actionsFor(String name) {
    return 'Actions for $name';
  }

  @override
  String selectedCount(int count) {
    return 'Selected ($count)';
  }

  @override
  String cleanupFailedMessage(String error) {
    return '$error\n\nYou can still disconnect this phone locally. If Home Assistant is still running, remove this phone’s Mobile App integration there.';
  }

  @override
  String ringThisPhoneFor(String name) {
    return 'Ring this phone for $name';
  }
}
