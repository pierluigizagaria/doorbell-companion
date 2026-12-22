import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_nl.dart';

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
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('nl'),
  ];

  /// No description provided for @connectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed'**
  String get connectionFailed;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in to Home Assistant…'**
  String get signingIn;

  /// No description provided for @invalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL'**
  String get invalidUrl;

  /// No description provided for @couldNotUpdateDoorbell.
  ///
  /// In en, this message translates to:
  /// **'Could not update the doorbell'**
  String get couldNotUpdateDoorbell;

  /// No description provided for @couldNotSaveActionSettings.
  ///
  /// In en, this message translates to:
  /// **'Could not save the action settings'**
  String get couldNotSaveActionSettings;

  /// No description provided for @couldNotUpdateActions.
  ///
  /// In en, this message translates to:
  /// **'Could not update the actions'**
  String get couldNotUpdateActions;

  /// No description provided for @couldNotUpdateVideoSettings.
  ///
  /// In en, this message translates to:
  /// **'Could not update video settings'**
  String get couldNotUpdateVideoSettings;

  /// No description provided for @couldNotRefreshDoorbells.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh doorbells'**
  String get couldNotRefreshDoorbells;

  /// No description provided for @couldNotDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Could not disconnect'**
  String get couldNotDisconnect;

  /// No description provided for @couldNotOpenCamera.
  ///
  /// In en, this message translates to:
  /// **'Could not open the camera'**
  String get couldNotOpenCamera;

  /// No description provided for @couldNotSendTestRing.
  ///
  /// In en, this message translates to:
  /// **'Could not send the test ring'**
  String get couldNotSendTestRing;

  /// No description provided for @refreshPreviews.
  ///
  /// In en, this message translates to:
  /// **'Refresh previews'**
  String get refreshPreviews;

  /// No description provided for @doorbells.
  ///
  /// In en, this message translates to:
  /// **'Doorbells'**
  String get doorbells;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @connectIntro.
  ///
  /// In en, this message translates to:
  /// **'Connect Home Assistant to get incoming calls with live video when someone rings.'**
  String get connectIntro;

  /// No description provided for @couldNotConnect.
  ///
  /// In en, this message translates to:
  /// **'Could not connect'**
  String get couldNotConnect;

  /// No description provided for @onYourNetwork.
  ///
  /// In en, this message translates to:
  /// **'On your network'**
  String get onYourNetwork;

  /// No description provided for @lookingForHomeAssistant.
  ///
  /// In en, this message translates to:
  /// **'Looking for Home Assistant…'**
  String get lookingForHomeAssistant;

  /// No description provided for @notAtHome.
  ///
  /// In en, this message translates to:
  /// **'Not at home? Enter your URL below.'**
  String get notAtHome;

  /// No description provided for @enterUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a URL'**
  String get enterUrl;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @settingUpCalls.
  ///
  /// In en, this message translates to:
  /// **'Setting up calls…'**
  String get settingUpCalls;

  /// No description provided for @callsPaused.
  ///
  /// In en, this message translates to:
  /// **'Calls paused'**
  String get callsPaused;

  /// No description provided for @allowNotifications.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get allowNotifications;

  /// No description provided for @allowNotificationsMessage.
  ///
  /// In en, this message translates to:
  /// **'Needed to ring this phone when someone is at the door.'**
  String get allowNotificationsMessage;

  /// No description provided for @seeWhoIsAtTheDoor.
  ///
  /// In en, this message translates to:
  /// **'See who is at the door'**
  String get seeWhoIsAtTheDoor;

  /// No description provided for @snapshotPermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications to get a camera snapshot when the doorbell rings.'**
  String get snapshotPermissionMessage;

  /// No description provided for @allowFullScreenCalls.
  ///
  /// In en, this message translates to:
  /// **'Allow full-screen calls'**
  String get allowFullScreenCalls;

  /// No description provided for @fullScreenMessage.
  ///
  /// In en, this message translates to:
  /// **'Needed to show the call over your lock screen.'**
  String get fullScreenMessage;

  /// No description provided for @callRegistrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Call registration failed'**
  String get callRegistrationFailed;

  /// No description provided for @registeringForCalls.
  ///
  /// In en, this message translates to:
  /// **'Registering for calls…'**
  String get registeringForCalls;

  /// No description provided for @waitingForPush.
  ///
  /// In en, this message translates to:
  /// **'Waiting for push registration.'**
  String get waitingForPush;

  /// No description provided for @noDoorbellsFound.
  ///
  /// In en, this message translates to:
  /// **'No doorbells found'**
  String get noDoorbellsFound;

  /// No description provided for @noDoorbellsOn.
  ///
  /// In en, this message translates to:
  /// **'No doorbells turned on'**
  String get noDoorbellsOn;

  /// No description provided for @pullToSearchAgain.
  ///
  /// In en, this message translates to:
  /// **'Pull down to search Home Assistant again'**
  String get pullToSearchAgain;

  /// No description provided for @turnOneOn.
  ///
  /// In en, this message translates to:
  /// **'Turn one on in Settings to test it here'**
  String get turnOneOn;

  /// No description provided for @viewLive.
  ///
  /// In en, this message translates to:
  /// **'View live'**
  String get viewLive;

  /// No description provided for @testRing.
  ///
  /// In en, this message translates to:
  /// **'Test ring'**
  String get testRing;

  /// No description provided for @sending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get sending;

  /// No description provided for @loadingPreview.
  ///
  /// In en, this message translates to:
  /// **'Loading preview…'**
  String get loadingPreview;

  /// No description provided for @previewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable'**
  String get previewUnavailable;

  /// No description provided for @defaultIcon.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultIcon;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @searchActions.
  ///
  /// In en, this message translates to:
  /// **'Search name or entity ID'**
  String get searchActions;

  /// No description provided for @noActionEntities.
  ///
  /// In en, this message translates to:
  /// **'No lock, cover, light, switch, button, script or automation entities found in Home Assistant. Pull down on the home screen to refresh.'**
  String get noActionEntities;

  /// No description provided for @noMatchingEntities.
  ///
  /// In en, this message translates to:
  /// **'No matching entities'**
  String get noMatchingEntities;

  /// No description provided for @onAllDoorbells.
  ///
  /// In en, this message translates to:
  /// **'On all doorbells'**
  String get onAllDoorbells;

  /// No description provided for @notFoundInHa.
  ///
  /// In en, this message translates to:
  /// **'Not found in Home Assistant'**
  String get notFoundInHa;

  /// No description provided for @additionalCallActions.
  ///
  /// In en, this message translates to:
  /// **'Additional call actions'**
  String get additionalCallActions;

  /// No description provided for @chooseIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose icon'**
  String get chooseIcon;

  /// No description provided for @enableOrDisable.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable'**
  String get enableOrDisable;

  /// No description provided for @notFoundInHaInline.
  ///
  /// In en, this message translates to:
  /// **'not found in Home Assistant'**
  String get notFoundInHaInline;

  /// No description provided for @alsoOnAllDoorbells.
  ///
  /// In en, this message translates to:
  /// **'also on all doorbells'**
  String get alsoOnAllDoorbells;

  /// No description provided for @allowOnLockScreen.
  ///
  /// In en, this message translates to:
  /// **'Allow on lock screen'**
  String get allowOnLockScreen;

  /// No description provided for @allowOnLockScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Otherwise the phone must be unlocked first. Applies to every doorbell.'**
  String get allowOnLockScreenSubtitle;

  /// No description provided for @addAction.
  ///
  /// In en, this message translates to:
  /// **'Add action'**
  String get addAction;

  /// No description provided for @disconnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Home Assistant?'**
  String get disconnectTitle;

  /// No description provided for @disconnectMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes this phone’s doorbell subscriptions and Mobile App registration from Home Assistant and revokes its sign-in session. The shared automation stays active for other phones.'**
  String get disconnectMessage;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @cleanupFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not clean up Home Assistant'**
  String get cleanupFailedTitle;

  /// No description provided for @disconnectThisPhone.
  ///
  /// In en, this message translates to:
  /// **'Disconnect this phone'**
  String get disconnectThisPhone;

  /// No description provided for @syncWithHa.
  ///
  /// In en, this message translates to:
  /// **'Sync with Home Assistant'**
  String get syncWithHa;

  /// No description provided for @doorbellsSynced.
  ///
  /// In en, this message translates to:
  /// **'Doorbells synced with Home Assistant'**
  String get doorbellsSynced;

  /// No description provided for @tapRefreshToScan.
  ///
  /// In en, this message translates to:
  /// **'Tap refresh to scan Home Assistant again'**
  String get tapRefreshToScan;

  /// No description provided for @chooseDoorbells.
  ///
  /// In en, this message translates to:
  /// **'Choose which doorbells ring this phone.'**
  String get chooseDoorbells;

  /// No description provided for @actionsForAllDoorbells.
  ///
  /// In en, this message translates to:
  /// **'Actions for all doorbells'**
  String get actionsForAllDoorbells;

  /// No description provided for @allDoorbells.
  ///
  /// In en, this message translates to:
  /// **'All doorbells'**
  String get allDoorbells;

  /// No description provided for @tapDoorbellToEdit.
  ///
  /// In en, this message translates to:
  /// **'Tap a doorbell to edit its call actions.'**
  String get tapDoorbellToEdit;

  /// No description provided for @followMotion.
  ///
  /// In en, this message translates to:
  /// **'Follow motion'**
  String get followMotion;

  /// No description provided for @followMotionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep nearby movement in view when video fills the screen.'**
  String get followMotionSubtitle;

  /// No description provided for @ringtone.
  ///
  /// In en, this message translates to:
  /// **'Ringtone'**
  String get ringtone;

  /// No description provided for @ringtoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Opens Android settings. Change Sound to pick the ringtone, or choose Silent to only vibrate.'**
  String get ringtoneHelp;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @fullScreenLockScreenCalls.
  ///
  /// In en, this message translates to:
  /// **'Full-screen lock screen calls'**
  String get fullScreenLockScreenCalls;

  /// No description provided for @snapshotNotifications.
  ///
  /// In en, this message translates to:
  /// **'Snapshot notifications'**
  String get snapshotNotifications;

  /// No description provided for @microphoneForTalkback.
  ///
  /// In en, this message translates to:
  /// **'Microphone for talkback'**
  String get microphoneForTalkback;

  /// No description provided for @connectedTo.
  ///
  /// In en, this message translates to:
  /// **'Connected to'**
  String get connectedTo;

  /// No description provided for @openHomeAssistant.
  ///
  /// In en, this message translates to:
  /// **'Open Home Assistant'**
  String get openHomeAssistant;

  /// No description provided for @disconnecting.
  ///
  /// In en, this message translates to:
  /// **'Disconnecting…'**
  String get disconnecting;

  /// No description provided for @allowed.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get allowed;

  /// No description provided for @notAllowed.
  ///
  /// In en, this message translates to:
  /// **'Not allowed · tap to allow'**
  String get notAllowed;

  /// No description provided for @ringIn.
  ///
  /// In en, this message translates to:
  /// **'Ring in {seconds}s'**
  String ringIn(int seconds);

  /// No description provided for @previewUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated at {time}'**
  String previewUpdatedAt(String time);

  /// No description provided for @previewRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed · Last updated at {time}'**
  String previewRefreshFailed(String time);

  /// No description provided for @iconFor.
  ///
  /// In en, this message translates to:
  /// **'Icon for {name}'**
  String iconFor(String name);

  /// No description provided for @actionsFor.
  ///
  /// In en, this message translates to:
  /// **'Actions for {name}'**
  String actionsFor(String name);

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'Selected ({count})'**
  String selectedCount(int count);

  /// No description provided for @cleanupFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'{error}\n\nYou can still disconnect this phone locally. If Home Assistant is still running, remove this phone’s Mobile App integration there.'**
  String cleanupFailedMessage(String error);

  /// No description provided for @ringThisPhoneFor.
  ///
  /// In en, this message translates to:
  /// **'Ring this phone for {name}'**
  String ringThisPhoneFor(String name);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'nl',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'nl':
      return AppLocalizationsNl();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
