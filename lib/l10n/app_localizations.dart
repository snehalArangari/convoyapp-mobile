import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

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
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// App name shown in the launcher, title bar and splash.
  ///
  /// In en, this message translates to:
  /// **'ConvoyApp'**
  String get appTitle;

  /// Short slogan on the splash screen.
  ///
  /// In en, this message translates to:
  /// **'Ride together. Talk together.'**
  String get splashTagline;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Your phone number'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'We\'ll send a 6-digit code by SMS.'**
  String get loginSubtitle;

  /// No description provided for @loginCountry.
  ///
  /// In en, this message translates to:
  /// **'Country code'**
  String get loginCountry;

  /// No description provided for @loginPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get loginPhoneLabel;

  /// No description provided for @loginPhoneHint.
  ///
  /// In en, this message translates to:
  /// **'98765 43210'**
  String get loginPhoneHint;

  /// No description provided for @loginPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid mobile number'**
  String get loginPhoneInvalid;

  /// No description provided for @loginSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get loginSendCode;

  /// No description provided for @loginSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Please log in again.'**
  String get loginSessionExpired;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get otpTitle;

  /// No description provided for @otpSentTo.
  ///
  /// In en, this message translates to:
  /// **'Sent to {phone}'**
  String otpSentTo(String phone);

  /// No description provided for @otpChangeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change number'**
  String get otpChangeNumber;

  /// No description provided for @otpVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get otpVerify;

  /// No description provided for @otpResendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {seconds}s'**
  String otpResendIn(int seconds);

  /// No description provided for @otpResend.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get otpResend;

  /// No description provided for @otpResent.
  ///
  /// In en, this message translates to:
  /// **'A new code is on its way.'**
  String get otpResent;

  /// No description provided for @otpFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get otpFieldLabel;

  /// No description provided for @otpDigitLabel.
  ///
  /// In en, this message translates to:
  /// **'Digit {index} of 6'**
  String otpDigitLabel(int index);

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your profile'**
  String get profileTitle;

  /// No description provided for @profileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your group sees this on the map.'**
  String get profileSubtitle;

  /// No description provided for @profileName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get profileName;

  /// No description provided for @profileNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter your name'**
  String get profileNameRequired;

  /// No description provided for @profileVehicleType.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get profileVehicleType;

  /// No description provided for @profileBike.
  ///
  /// In en, this message translates to:
  /// **'Bike'**
  String get profileBike;

  /// No description provided for @profileCar.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get profileCar;

  /// No description provided for @profileVehicleLabel.
  ///
  /// In en, this message translates to:
  /// **'Vehicle (optional)'**
  String get profileVehicleLabel;

  /// No description provided for @profileVehicleLabelHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Black Royal Enfield'**
  String get profileVehicleLabelHint;

  /// No description provided for @profileColor.
  ///
  /// In en, this message translates to:
  /// **'Your colour on the map'**
  String get profileColor;

  /// No description provided for @profileColorOption.
  ///
  /// In en, this message translates to:
  /// **'Colour {index}'**
  String profileColorOption(int index);

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @homeGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hi {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeActiveTrip.
  ///
  /// In en, this message translates to:
  /// **'Trip in progress'**
  String get homeActiveTrip;

  /// No description provided for @homeResumeTrip.
  ///
  /// In en, this message translates to:
  /// **'Resume trip'**
  String get homeResumeTrip;

  /// No description provided for @homeTripDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get homeTripDetails;

  /// No description provided for @homeMembers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rider} other{{count} riders}}'**
  String homeMembers(int count);

  /// No description provided for @homeCreateTrip.
  ///
  /// In en, this message translates to:
  /// **'Create trip'**
  String get homeCreateTrip;

  /// No description provided for @homeJoinTrip.
  ///
  /// In en, this message translates to:
  /// **'Join with code'**
  String get homeJoinTrip;

  /// No description provided for @homeHistory.
  ///
  /// In en, this message translates to:
  /// **'Past trips'**
  String get homeHistory;

  /// No description provided for @homeHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your finished trips will appear here.'**
  String get homeHistoryEmpty;

  /// No description provided for @homeLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get homeLoadMore;

  /// No description provided for @homeSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get homeSettings;

  /// No description provided for @homeLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get homeLogout;

  /// No description provided for @homeNoDestination.
  ///
  /// In en, this message translates to:
  /// **'No destination'**
  String get homeNoDestination;

  /// No description provided for @homeTripEndedOn.
  ///
  /// In en, this message translates to:
  /// **'Ended {date}'**
  String homeTripEndedOn(String date);

  /// No description provided for @createTitle.
  ///
  /// In en, this message translates to:
  /// **'Create trip'**
  String get createTitle;

  /// No description provided for @createName.
  ///
  /// In en, this message translates to:
  /// **'Trip name'**
  String get createName;

  /// No description provided for @createNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Sunday ride to Lonavala'**
  String get createNameHint;

  /// No description provided for @createNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Please give the trip a name'**
  String get createNameRequired;

  /// No description provided for @createDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination (optional)'**
  String get createDestination;

  /// No description provided for @createPickOnMap.
  ///
  /// In en, this message translates to:
  /// **'Pick on map'**
  String get createPickOnMap;

  /// No description provided for @createChangeDestination.
  ///
  /// In en, this message translates to:
  /// **'Change destination'**
  String get createChangeDestination;

  /// No description provided for @createClearDestination.
  ///
  /// In en, this message translates to:
  /// **'Remove destination'**
  String get createClearDestination;

  /// No description provided for @createSubmit.
  ///
  /// In en, this message translates to:
  /// **'Create trip'**
  String get createSubmit;

  /// No description provided for @createdTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip created'**
  String get createdTitle;

  /// No description provided for @createdShareHint.
  ///
  /// In en, this message translates to:
  /// **'Share this code with your group so they can join.'**
  String get createdShareHint;

  /// No description provided for @createdCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Join code {code}'**
  String createdCodeLabel(String code);

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get copyCode;

  /// No description provided for @codeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get codeCopied;

  /// No description provided for @shareCode.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareCode;

  /// No description provided for @shareMessage.
  ///
  /// In en, this message translates to:
  /// **'Join my ride \"{trip}\" on ConvoyApp! Open the app, tap \"Join with code\" and enter {code}.'**
  String shareMessage(String trip, String code);

  /// No description provided for @shareSubject.
  ///
  /// In en, this message translates to:
  /// **'Join my ConvoyApp ride'**
  String get shareSubject;

  /// No description provided for @openTrip.
  ///
  /// In en, this message translates to:
  /// **'Open trip'**
  String get openTrip;

  /// No description provided for @joinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join a trip'**
  String get joinTitle;

  /// No description provided for @joinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-character code from the trip owner.'**
  String get joinSubtitle;

  /// No description provided for @joinCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Trip code'**
  String get joinCodeLabel;

  /// No description provided for @joinConfusableHint.
  ///
  /// In en, this message translates to:
  /// **'Codes never contain O, 0, I or 1. Try a similar letter or number.'**
  String get joinConfusableHint;

  /// No description provided for @joinSubmit.
  ///
  /// In en, this message translates to:
  /// **'Join trip'**
  String get joinSubmit;

  /// No description provided for @pickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick destination'**
  String get pickerTitle;

  /// No description provided for @pickerHint.
  ///
  /// In en, this message translates to:
  /// **'Search above, or move the map so the red pin is on your destination. The blue dot is you.'**
  String get pickerHint;

  /// No description provided for @pickerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search a place, e.g. Lonavala'**
  String get pickerSearchHint;

  /// No description provided for @pickerClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get pickerClearSearch;

  /// No description provided for @pickerSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed. Check your internet and try again.'**
  String get pickerSearchFailed;

  /// No description provided for @pickerNoResults.
  ///
  /// In en, this message translates to:
  /// **'No places found. Try another spelling, or move the map instead.'**
  String get pickerNoResults;

  /// No description provided for @pickerMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Show my location'**
  String get pickerMyLocation;

  /// No description provided for @pickerYouAreHere.
  ///
  /// In en, this message translates to:
  /// **'You are here'**
  String get pickerYouAreHere;

  /// No description provided for @pickerLocationBlocked.
  ///
  /// In en, this message translates to:
  /// **'Location is blocked for ConvoyApp. Allow it in Settings to see where you are.'**
  String get pickerLocationBlocked;

  /// No description provided for @pickerGpsOff.
  ///
  /// In en, this message translates to:
  /// **'Turn on location (GPS) to see where you are.'**
  String get pickerGpsOff;

  /// No description provided for @pickerNoFix.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find your location yet. Go near a window or outside and try again.'**
  String get pickerNoFix;

  /// No description provided for @pickerName.
  ///
  /// In en, this message translates to:
  /// **'Destination name'**
  String get pickerName;

  /// No description provided for @pickerNameHint.
  ///
  /// In en, this message translates to:
  /// **'Shown to the riders, e.g. Lonavala'**
  String get pickerNameHint;

  /// No description provided for @pickerUse.
  ///
  /// In en, this message translates to:
  /// **'Use this place'**
  String get pickerUse;

  /// No description provided for @detailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get detailsTitle;

  /// No description provided for @detailsCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get detailsCode;

  /// No description provided for @detailsDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get detailsDestination;

  /// No description provided for @detailsMembers.
  ///
  /// In en, this message translates to:
  /// **'Riders'**
  String get detailsMembers;

  /// No description provided for @detailsOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get detailsOwner;

  /// No description provided for @detailsYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get detailsYou;

  /// No description provided for @detailsOpenLiveMap.
  ///
  /// In en, this message translates to:
  /// **'Open live map'**
  String get detailsOpenLiveMap;

  /// No description provided for @detailsEnded.
  ///
  /// In en, this message translates to:
  /// **'This trip has ended.'**
  String get detailsEnded;

  /// No description provided for @detailsLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave trip'**
  String get detailsLeave;

  /// No description provided for @detailsEnd.
  ///
  /// In en, this message translates to:
  /// **'End trip for everyone'**
  String get detailsEnd;

  /// No description provided for @detailsRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from trip'**
  String get detailsRemove;

  /// No description provided for @detailsEditDestination.
  ///
  /// In en, this message translates to:
  /// **'Change destination'**
  String get detailsEditDestination;

  /// No description provided for @confirmLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this trip?'**
  String get confirmLeaveTitle;

  /// No description provided for @confirmLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'You will stop sharing your location with the group.'**
  String get confirmLeaveBody;

  /// No description provided for @confirmLeaveOwnerBody.
  ///
  /// In en, this message translates to:
  /// **'You are the owner. Ownership passes to the rider who joined earliest.'**
  String get confirmLeaveOwnerBody;

  /// No description provided for @confirmEndTitle.
  ///
  /// In en, this message translates to:
  /// **'End the trip for everyone?'**
  String get confirmEndTitle;

  /// No description provided for @confirmEndBody.
  ///
  /// In en, this message translates to:
  /// **'Everyone stops sharing location and the trip moves to history. This cannot be undone.'**
  String get confirmEndBody;

  /// No description provided for @confirmRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String confirmRemoveTitle(String name);

  /// No description provided for @confirmRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'They will be disconnected from the map and voice immediately.'**
  String get confirmRemoveBody;

  /// No description provided for @tripLeft.
  ///
  /// In en, this message translates to:
  /// **'You left the trip'**
  String get tripLeft;

  /// No description provided for @tripEnded.
  ///
  /// In en, this message translates to:
  /// **'Trip ended'**
  String get tripEnded;

  /// No description provided for @memberRemoved.
  ///
  /// In en, this message translates to:
  /// **'Rider removed'**
  String get memberRemoved;

  /// No description provided for @destinationUpdated.
  ///
  /// In en, this message translates to:
  /// **'Destination updated'**
  String get destinationUpdated;

  /// No description provided for @unnamedRider.
  ///
  /// In en, this message translates to:
  /// **'Rider'**
  String get unnamedRider;

  /// No description provided for @liveConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get liveConnecting;

  /// No description provided for @liveConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get liveConnected;

  /// No description provided for @liveReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting'**
  String get liveReconnecting;

  /// No description provided for @liveOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get liveOffline;

  /// No description provided for @liveClosed.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get liveClosed;

  /// No description provided for @liveRiders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rider} other{{count} riders}}'**
  String liveRiders(int count);

  /// No description provided for @liveFitAll.
  ///
  /// In en, this message translates to:
  /// **'Show everyone'**
  String get liveFitAll;

  /// No description provided for @liveFollowMe.
  ///
  /// In en, this message translates to:
  /// **'Follow me'**
  String get liveFollowMe;

  /// No description provided for @liveStopFollowing.
  ///
  /// In en, this message translates to:
  /// **'Stop following me'**
  String get liveStopFollowing;

  /// No description provided for @liveYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get liveYou;

  /// No description provided for @liveSpeaking.
  ///
  /// In en, this message translates to:
  /// **'Speaking'**
  String get liveSpeaking;

  /// No description provided for @liveWaitingForLocation.
  ///
  /// In en, this message translates to:
  /// **'No location yet'**
  String get liveWaitingForLocation;

  /// No description provided for @liveAway.
  ///
  /// In en, this message translates to:
  /// **'{distance} away'**
  String liveAway(String distance);

  /// No description provided for @liveSpeed.
  ///
  /// In en, this message translates to:
  /// **'{speed} km/h'**
  String liveSpeed(int speed);

  /// No description provided for @liveBattery.
  ///
  /// In en, this message translates to:
  /// **'Battery {percent}%'**
  String liveBattery(int percent);

  /// No description provided for @liveStatusOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get liveStatusOnline;

  /// No description provided for @liveStatusStale.
  ///
  /// In en, this message translates to:
  /// **'Signal weak'**
  String get liveStatusStale;

  /// No description provided for @liveStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get liveStatusOffline;

  /// No description provided for @liveLastSeen.
  ///
  /// In en, this message translates to:
  /// **'Last seen {time}'**
  String liveLastSeen(String time);

  /// No description provided for @relJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get relJustNow;

  /// No description provided for @relSecondsAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} s ago'**
  String relSecondsAgo(int n);

  /// No description provided for @relMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} min ago'**
  String relMinutesAgo(int n);

  /// No description provided for @relHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n} h ago'**
  String relHoursAgo(int n);

  /// No description provided for @liveDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get liveDestination;

  /// No description provided for @liveConnectingToGroup.
  ///
  /// In en, this message translates to:
  /// **'Connecting to your group…'**
  String get liveConnectingToGroup;

  /// No description provided for @liveMenu.
  ///
  /// In en, this message translates to:
  /// **'Trip menu'**
  String get liveMenu;

  /// No description provided for @liveShareCode.
  ///
  /// In en, this message translates to:
  /// **'Share trip code'**
  String get liveShareCode;

  /// No description provided for @liveTripDetails.
  ///
  /// In en, this message translates to:
  /// **'Trip details'**
  String get liveTripDetails;

  /// No description provided for @liveSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get liveSettings;

  /// No description provided for @liveTripEndedMessage.
  ///
  /// In en, this message translates to:
  /// **'The trip has ended.'**
  String get liveTripEndedMessage;

  /// No description provided for @liveRemovedMessage.
  ///
  /// In en, this message translates to:
  /// **'You were removed from the trip.'**
  String get liveRemovedMessage;

  /// No description provided for @liveLeftMessage.
  ///
  /// In en, this message translates to:
  /// **'You left the trip.'**
  String get liveLeftMessage;

  /// No description provided for @liveNotMemberMessage.
  ///
  /// In en, this message translates to:
  /// **'You are no longer part of this trip.'**
  String get liveNotMemberMessage;

  /// No description provided for @liveSessionExpiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Please log in again.'**
  String get liveSessionExpiredMessage;

  /// No description provided for @trackingNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Sharing your location'**
  String get trackingNotificationTitle;

  /// No description provided for @trackingNotificationText.
  ///
  /// In en, this message translates to:
  /// **'ConvoyApp is sharing your location with {trip}'**
  String trackingNotificationText(String trip);

  /// No description provided for @trackingStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get trackingStop;

  /// No description provided for @trackingOffBanner.
  ///
  /// In en, this message translates to:
  /// **'Your location is not being shared.'**
  String get trackingOffBanner;

  /// No description provided for @trackingPausedBanner.
  ///
  /// In en, this message translates to:
  /// **'Location sharing is paused.'**
  String get trackingPausedBanner;

  /// No description provided for @trackingGpsOffBanner.
  ///
  /// In en, this message translates to:
  /// **'Location (GPS) is switched off.'**
  String get trackingGpsOffBanner;

  /// No description provided for @trackingFix.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get trackingFix;

  /// No description provided for @trackingResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get trackingResume;

  /// No description provided for @trackingTurnOnGps.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get trackingTurnOnGps;

  /// No description provided for @trackingNoBackgroundService.
  ///
  /// In en, this message translates to:
  /// **'Sharing stops when the app is closed: background service unavailable.'**
  String get trackingNoBackgroundService;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Share your location'**
  String get setupTitle;

  /// No description provided for @setupIntro.
  ///
  /// In en, this message translates to:
  /// **'So your group can see you on the map, ConvoyApp needs a few permissions. You stay in control: sharing stops when you leave or end the trip, or tap Stop in the notification.'**
  String get setupIntro;

  /// No description provided for @setupLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get setupLocationTitle;

  /// No description provided for @setupLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Required. Shows your position to the riders in this trip only.'**
  String get setupLocationBody;

  /// No description provided for @setupBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow all the time'**
  String get setupBackgroundTitle;

  /// No description provided for @setupBackgroundBody.
  ///
  /// In en, this message translates to:
  /// **'Recommended. Keeps sharing working with the screen locked or the phone in your pocket. On the next screen choose \"Allow all the time\".'**
  String get setupBackgroundBody;

  /// No description provided for @setupNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get setupNotificationsTitle;

  /// No description provided for @setupNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Shows a notification while you share, with a Stop button.'**
  String get setupNotificationsBody;

  /// No description provided for @setupGpsTitle.
  ///
  /// In en, this message translates to:
  /// **'Location services'**
  String get setupGpsTitle;

  /// No description provided for @setupGpsBody.
  ///
  /// In en, this message translates to:
  /// **'Your phone\'s location (GPS) must be on.'**
  String get setupGpsBody;

  /// No description provided for @setupAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get setupAllow;

  /// No description provided for @setupOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get setupOpenSettings;

  /// No description provided for @setupTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get setupTurnOn;

  /// No description provided for @setupDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get setupDone;

  /// No description provided for @setupDeniedForever.
  ///
  /// In en, this message translates to:
  /// **'Blocked. Allow it in App settings > Permissions.'**
  String get setupDeniedForever;

  /// No description provided for @setupStart.
  ///
  /// In en, this message translates to:
  /// **'Start sharing'**
  String get setupStart;

  /// No description provided for @setupNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get setupNotNow;

  /// No description provided for @pttHoldToTalk.
  ///
  /// In en, this message translates to:
  /// **'Hold to talk'**
  String get pttHoldToTalk;

  /// No description provided for @pttTapToTalk.
  ///
  /// In en, this message translates to:
  /// **'Tap to talk'**
  String get pttTapToTalk;

  /// No description provided for @pttTapToStop.
  ///
  /// In en, this message translates to:
  /// **'Tap to stop'**
  String get pttTapToStop;

  /// No description provided for @pttTalking.
  ///
  /// In en, this message translates to:
  /// **'Talking…'**
  String get pttTalking;

  /// No description provided for @pttConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting voice…'**
  String get pttConnecting;

  /// No description provided for @pttMutedByOwner.
  ///
  /// In en, this message translates to:
  /// **'Muted by the trip owner'**
  String get pttMutedByOwner;

  /// No description provided for @pttUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice unavailable'**
  String get pttUnavailable;

  /// No description provided for @pttRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get pttRetry;

  /// No description provided for @pttAllowMic.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone to talk'**
  String get pttAllowMic;

  /// No description provided for @pttDisabled.
  ///
  /// In en, this message translates to:
  /// **'Voice is off for this trip'**
  String get pttDisabled;

  /// No description provided for @pttEnded.
  ///
  /// In en, this message translates to:
  /// **'Voice has ended'**
  String get pttEnded;

  /// No description provided for @pttFloorBusy.
  ///
  /// In en, this message translates to:
  /// **'{name} is talking'**
  String pttFloorBusy(String name);

  /// No description provided for @pttButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Push to talk'**
  String get pttButtonLabel;

  /// No description provided for @micRationaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Talk to your group'**
  String get micRationaleTitle;

  /// No description provided for @micRationaleBody.
  ///
  /// In en, this message translates to:
  /// **'ConvoyApp uses the microphone only while you hold the talk button. Your voice goes to the riders in this trip only.'**
  String get micRationaleBody;

  /// No description provided for @micRationaleAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone'**
  String get micRationaleAllow;

  /// No description provided for @audioRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Play voice through'**
  String get audioRouteTitle;

  /// No description provided for @audioRouteButton.
  ///
  /// In en, this message translates to:
  /// **'Audio output'**
  String get audioRouteButton;

  /// No description provided for @routeSpeaker.
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get routeSpeaker;

  /// No description provided for @routeEarpiece.
  ///
  /// In en, this message translates to:
  /// **'Phone earpiece'**
  String get routeEarpiece;

  /// No description provided for @routeBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth headset'**
  String get routeBluetooth;

  /// No description provided for @routeWired.
  ///
  /// In en, this message translates to:
  /// **'Wired headset'**
  String get routeWired;

  /// No description provided for @alertLeftBehind.
  ///
  /// In en, this message translates to:
  /// **'{name} is {distance} behind'**
  String alertLeftBehind(String name, String distance);

  /// No description provided for @alertLeftBehindNoDistance.
  ///
  /// In en, this message translates to:
  /// **'{name} is falling behind'**
  String alertLeftBehindNoDistance(String name);

  /// No description provided for @alertBackOnTrack.
  ///
  /// In en, this message translates to:
  /// **'{name} is back with the group'**
  String alertBackOnTrack(String name);

  /// No description provided for @alertStopped.
  ///
  /// In en, this message translates to:
  /// **'{name} has stopped while the group is moving'**
  String alertStopped(String name);

  /// No description provided for @alertLowBattery.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s battery is low ({percent}%)'**
  String alertLowBattery(String name, int percent);

  /// No description provided for @alertLowBatteryNoPercent.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s battery is low'**
  String alertLowBatteryNoPercent(String name);

  /// No description provided for @alertGeneric.
  ///
  /// In en, this message translates to:
  /// **'{name}: {message}'**
  String alertGeneric(String name, String message);

  /// No description provided for @alertDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get alertDismiss;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsProfile;

  /// No description provided for @settingsEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get settingsEditProfile;

  /// No description provided for @settingsEditProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get settingsEditProfileTitle;

  /// No description provided for @settingsRide.
  ///
  /// In en, this message translates to:
  /// **'While riding'**
  String get settingsRide;

  /// No description provided for @settingsKeepAwake.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on during a trip'**
  String get settingsKeepAwake;

  /// No description provided for @settingsKeepAwakeHint.
  ///
  /// In en, this message translates to:
  /// **'Uses more battery; handy with a phone mount.'**
  String get settingsKeepAwakeHint;

  /// No description provided for @settingsToggleTalk.
  ///
  /// In en, this message translates to:
  /// **'Tap to talk (instead of hold)'**
  String get settingsToggleTalk;

  /// No description provided for @settingsToggleTalkHint.
  ///
  /// In en, this message translates to:
  /// **'Tap once to start talking and again to stop.'**
  String get settingsToggleTalkHint;

  /// No description provided for @settingsPermissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get settingsPermissions;

  /// No description provided for @settingsPermissionsHint.
  ///
  /// In en, this message translates to:
  /// **'Fix anything that is not green so sharing and voice keep working.'**
  String get settingsPermissionsHint;

  /// No description provided for @permLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get permLocation;

  /// No description provided for @permBackground.
  ///
  /// In en, this message translates to:
  /// **'Location all the time'**
  String get permBackground;

  /// No description provided for @permNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get permNotifications;

  /// No description provided for @permMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Microphone'**
  String get permMicrophone;

  /// No description provided for @permBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth headsets'**
  String get permBluetooth;

  /// No description provided for @permBattery.
  ///
  /// In en, this message translates to:
  /// **'Unrestricted battery'**
  String get permBattery;

  /// No description provided for @permGps.
  ///
  /// In en, this message translates to:
  /// **'GPS switched on'**
  String get permGps;

  /// No description provided for @permGranted.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get permGranted;

  /// No description provided for @permDenied.
  ///
  /// In en, this message translates to:
  /// **'Not allowed'**
  String get permDenied;

  /// No description provided for @permBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked: open settings'**
  String get permBlocked;

  /// No description provided for @permFix.
  ///
  /// In en, this message translates to:
  /// **'Fix'**
  String get permFix;

  /// No description provided for @settingsBatteryHelp.
  ///
  /// In en, this message translates to:
  /// **'Battery saver help'**
  String get settingsBatteryHelp;

  /// No description provided for @settingsBatteryHelpHint.
  ///
  /// In en, this message translates to:
  /// **'Stop your phone from closing ConvoyApp in your pocket.'**
  String get settingsBatteryHelpHint;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsMockMode.
  ///
  /// In en, this message translates to:
  /// **'Mock mode: simulated server and riders'**
  String get settingsMockMode;

  /// No description provided for @settingsLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get settingsLogout;

  /// No description provided for @settingsLogoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get settingsLogoutConfirmTitle;

  /// No description provided for @settingsLogoutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Location sharing stops. You can log in again with your phone number.'**
  String get settingsLogoutConfirmBody;

  /// No description provided for @batteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep ConvoyApp running'**
  String get batteryTitle;

  /// No description provided for @batteryIntro.
  ///
  /// In en, this message translates to:
  /// **'Many phones close apps in the background to save battery. That stops location sharing and voice during a ride. Do these steps once before your first trip.'**
  String get batteryIntro;

  /// No description provided for @batteryStep1Title.
  ///
  /// In en, this message translates to:
  /// **'1. Allow unrestricted battery'**
  String get batteryStep1Title;

  /// No description provided for @batteryStep1Body.
  ///
  /// In en, this message translates to:
  /// **'Lets Android keep ConvoyApp running in your pocket.'**
  String get batteryStep1Body;

  /// No description provided for @batteryAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get batteryAllow;

  /// No description provided for @batteryAllowed.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get batteryAllowed;

  /// No description provided for @batteryStep2Title.
  ///
  /// In en, this message translates to:
  /// **'2. Phone-specific settings'**
  String get batteryStep2Title;

  /// No description provided for @batteryStep2Body.
  ///
  /// In en, this message translates to:
  /// **'Find your phone brand below and follow the steps.'**
  String get batteryStep2Body;

  /// No description provided for @batteryStep3Title.
  ///
  /// In en, this message translates to:
  /// **'3. Lock the app in Recents'**
  String get batteryStep3Title;

  /// No description provided for @batteryStep3Body.
  ///
  /// In en, this message translates to:
  /// **'Open the Recent apps screen, then long-press or pull down on ConvoyApp and choose the lock icon. Swiping it away stops sharing.'**
  String get batteryStep3Body;

  /// No description provided for @batteryMoreInfo.
  ///
  /// In en, this message translates to:
  /// **'More details for your phone'**
  String get batteryMoreInfo;

  /// No description provided for @batteryVivo.
  ///
  /// In en, this message translates to:
  /// **'Vivo / iQOO'**
  String get batteryVivo;

  /// No description provided for @batteryVivoSteps.
  ///
  /// In en, this message translates to:
  /// **'Settings > Battery > Background power consumption management > ConvoyApp > Allow.\nSettings > Apps & permissions > Permission management > Autostart > ConvoyApp ON (on some versions: i Manager > App manager > Autostart manager).\nSettings > Battery > turn off Power saving mode during rides.'**
  String get batteryVivoSteps;

  /// No description provided for @batteryXiaomi.
  ///
  /// In en, this message translates to:
  /// **'Xiaomi / Redmi / POCO'**
  String get batteryXiaomi;

  /// No description provided for @batteryXiaomiSteps.
  ///
  /// In en, this message translates to:
  /// **'Settings > Apps > Manage apps > ConvoyApp > Autostart ON.\nSame screen > Battery saver > No restrictions.\nSettings > Battery > turn off Battery saver during rides.'**
  String get batteryXiaomiSteps;

  /// No description provided for @batteryOppo.
  ///
  /// In en, this message translates to:
  /// **'Oppo / Realme / OnePlus'**
  String get batteryOppo;

  /// No description provided for @batteryOppoSteps.
  ///
  /// In en, this message translates to:
  /// **'Settings > Battery > App battery management (or More settings > Optimise battery use) > ConvoyApp > Allow background activity / Don\'t optimise.\nSettings > Apps > ConvoyApp > Auto launch ON.'**
  String get batteryOppoSteps;

  /// No description provided for @batterySamsung.
  ///
  /// In en, this message translates to:
  /// **'Samsung'**
  String get batterySamsung;

  /// No description provided for @batterySamsungSteps.
  ///
  /// In en, this message translates to:
  /// **'Settings > Apps > ConvoyApp > Battery > Unrestricted.\nSettings > Battery > Background usage limits > make sure ConvoyApp is not in Sleeping or Deep sleeping apps.'**
  String get batterySamsungSteps;

  /// No description provided for @batteryOther.
  ///
  /// In en, this message translates to:
  /// **'Other phones'**
  String get batteryOther;

  /// No description provided for @batteryOtherSteps.
  ///
  /// In en, this message translates to:
  /// **'Settings > Apps > ConvoyApp > Battery > Unrestricted (or Don\'t optimise).\nTurn off battery saver during rides.'**
  String get batteryOtherSteps;

  /// No description provided for @liveFocusRider.
  ///
  /// In en, this message translates to:
  /// **'Show {name} on the map'**
  String liveFocusRider(String name);

  /// No description provided for @errorNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Check your network and try again.'**
  String get errorNoInternet;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server is taking too long. Try again.'**
  String get errorTimeout;

  /// No description provided for @errorServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Try again in a moment.'**
  String get errorServer;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment.'**
  String get errorRateLimited;

  /// No description provided for @errorSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Please log in again.'**
  String get errorSessionExpired;

  /// No description provided for @errorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have access to this.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found.'**
  String get errorNotFound;

  /// No description provided for @errorValidation.
  ///
  /// In en, this message translates to:
  /// **'Please check what you entered.'**
  String get errorValidation;

  /// No description provided for @errorUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorUnexpected;

  /// No description provided for @errorOtpRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many code requests. Try again in {minutes} min.'**
  String errorOtpRateLimited(int minutes);

  /// No description provided for @errorOtpBlocked.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong codes. Try again in {minutes} min.'**
  String errorOtpBlocked(int minutes);

  /// No description provided for @errorOtpWrong.
  ///
  /// In en, this message translates to:
  /// **'That code is not correct.'**
  String get errorOtpWrong;

  /// No description provided for @errorOtpWrongAttempts.
  ///
  /// In en, this message translates to:
  /// **'That code is not correct. {count, plural, =1{1 attempt left} other{{count} attempts left}}.'**
  String errorOtpWrongAttempts(int count);

  /// No description provided for @errorOtpExpired.
  ///
  /// In en, this message translates to:
  /// **'This code has expired. Request a new one.'**
  String get errorOtpExpired;

  /// No description provided for @errorTripNotFound.
  ///
  /// In en, this message translates to:
  /// **'No trip found with this code. Check it and try again.'**
  String get errorTripNotFound;

  /// No description provided for @errorTripEnded.
  ///
  /// In en, this message translates to:
  /// **'This trip has already ended.'**
  String get errorTripEnded;

  /// No description provided for @errorAlreadyMember.
  ///
  /// In en, this message translates to:
  /// **'You are already in this trip.'**
  String get errorAlreadyMember;

  /// No description provided for @errorAlreadyInActiveTrip.
  ///
  /// In en, this message translates to:
  /// **'You are already in an active trip. Leave it before joining or creating another.'**
  String get errorAlreadyInActiveTrip;

  /// No description provided for @errorTripFull.
  ///
  /// In en, this message translates to:
  /// **'This trip is full ({max} riders).'**
  String errorTripFull(int max);

  /// No description provided for @errorNotTripMember.
  ///
  /// In en, this message translates to:
  /// **'You are not a member of this trip.'**
  String get errorNotTripMember;

  /// No description provided for @errorNotTripOwner.
  ///
  /// In en, this message translates to:
  /// **'Only the trip owner can do this.'**
  String get errorNotTripOwner;

  /// No description provided for @errorCannotRemoveSelf.
  ///
  /// In en, this message translates to:
  /// **'You can\'t remove yourself. Leave or end the trip instead.'**
  String get errorCannotRemoveSelf;

  /// No description provided for @errorMemberNotFound.
  ///
  /// In en, this message translates to:
  /// **'This rider is no longer in the trip.'**
  String get errorMemberNotFound;

  /// No description provided for @navShowDirections.
  ///
  /// In en, this message translates to:
  /// **'Show directions'**
  String get navShowDirections;

  /// No description provided for @navHideDirections.
  ///
  /// In en, this message translates to:
  /// **'Hide directions'**
  String get navHideDirections;

  /// No description provided for @navFindingRoute.
  ///
  /// In en, this message translates to:
  /// **'Finding the route…'**
  String get navFindingRoute;

  /// No description provided for @navRerouting.
  ///
  /// In en, this message translates to:
  /// **'Off route. Finding a new route…'**
  String get navRerouting;

  /// No description provided for @navWaitingForLocation.
  ///
  /// In en, this message translates to:
  /// **'Directions start when your location is found…'**
  String get navWaitingForLocation;

  /// No description provided for @navFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get directions. Check your internet.'**
  String get navFailed;

  /// No description provided for @navNoRoute.
  ///
  /// In en, this message translates to:
  /// **'No road route found to the destination.'**
  String get navNoRoute;

  /// No description provided for @navRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get navRetry;

  /// No description provided for @navArrived.
  ///
  /// In en, this message translates to:
  /// **'You have arrived at {destination}'**
  String navArrived(String destination);

  /// No description provided for @navSummary.
  ///
  /// In en, this message translates to:
  /// **'{distance} · {duration} · arrive {time}'**
  String navSummary(String distance, String duration, String time);

  /// No description provided for @navShowSteps.
  ///
  /// In en, this message translates to:
  /// **'Show all turns'**
  String get navShowSteps;

  /// No description provided for @navStepsTitle.
  ///
  /// In en, this message translates to:
  /// **'Directions to {destination}'**
  String navStepsTitle(String destination);

  /// No description provided for @navCredit.
  ///
  /// In en, this message translates to:
  /// **'Routes by OSRM using OpenStreetMap data. Always follow road signs and traffic rules.'**
  String get navCredit;

  /// No description provided for @navStart.
  ///
  /// In en, this message translates to:
  /// **'Start riding'**
  String get navStart;

  /// No description provided for @navStartOnto.
  ///
  /// In en, this message translates to:
  /// **'Start on {road}'**
  String navStartOnto(String road);

  /// No description provided for @navArrive.
  ///
  /// In en, this message translates to:
  /// **'Arrive at {destination}'**
  String navArrive(String destination);

  /// No description provided for @navTurn.
  ///
  /// In en, this message translates to:
  /// **'Turn {direction}'**
  String navTurn(String direction);

  /// No description provided for @navTurnOnto.
  ///
  /// In en, this message translates to:
  /// **'Turn {direction} onto {road}'**
  String navTurnOnto(String direction, String road);

  /// No description provided for @navContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue straight'**
  String get navContinue;

  /// No description provided for @navContinueOnto.
  ///
  /// In en, this message translates to:
  /// **'Continue on {road}'**
  String navContinueOnto(String road);

  /// No description provided for @navKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep {direction}'**
  String navKeep(String direction);

  /// No description provided for @navKeepOnto.
  ///
  /// In en, this message translates to:
  /// **'Keep {direction} onto {road}'**
  String navKeepOnto(String direction, String road);

  /// No description provided for @navRoundabout.
  ///
  /// In en, this message translates to:
  /// **'Enter the roundabout'**
  String get navRoundabout;

  /// No description provided for @navRoundaboutOnto.
  ///
  /// In en, this message translates to:
  /// **'At the roundabout, exit onto {road}'**
  String navRoundaboutOnto(String road);

  /// No description provided for @navRoundaboutExit.
  ///
  /// In en, this message translates to:
  /// **'At the roundabout, take exit {exit}'**
  String navRoundaboutExit(int exit);

  /// No description provided for @navRoundaboutExitOnto.
  ///
  /// In en, this message translates to:
  /// **'At the roundabout, take exit {exit} onto {road}'**
  String navRoundaboutExitOnto(int exit, String road);

  /// No description provided for @navUturn.
  ///
  /// In en, this message translates to:
  /// **'Make a U-turn'**
  String get navUturn;

  /// No description provided for @navMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get navMerge;

  /// No description provided for @navMergeOnto.
  ///
  /// In en, this message translates to:
  /// **'Merge onto {road}'**
  String navMergeOnto(String road);

  /// No description provided for @navRampOn.
  ///
  /// In en, this message translates to:
  /// **'Take the ramp'**
  String get navRampOn;

  /// No description provided for @navRampOnOnto.
  ///
  /// In en, this message translates to:
  /// **'Take the ramp onto {road}'**
  String navRampOnOnto(String road);

  /// No description provided for @navRampOff.
  ///
  /// In en, this message translates to:
  /// **'Take the exit'**
  String get navRampOff;

  /// No description provided for @navRampOffOnto.
  ///
  /// In en, this message translates to:
  /// **'Take the exit to {road}'**
  String navRampOffOnto(String road);

  /// No description provided for @navDirStraight.
  ///
  /// In en, this message translates to:
  /// **'straight'**
  String get navDirStraight;

  /// No description provided for @navDirSlightLeft.
  ///
  /// In en, this message translates to:
  /// **'slightly left'**
  String get navDirSlightLeft;

  /// No description provided for @navDirLeft.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get navDirLeft;

  /// No description provided for @navDirSharpLeft.
  ///
  /// In en, this message translates to:
  /// **'sharp left'**
  String get navDirSharpLeft;

  /// No description provided for @navDirSlightRight.
  ///
  /// In en, this message translates to:
  /// **'slightly right'**
  String get navDirSlightRight;

  /// No description provided for @navDirRight.
  ///
  /// In en, this message translates to:
  /// **'right'**
  String get navDirRight;

  /// No description provided for @navDirSharpRight.
  ///
  /// In en, this message translates to:
  /// **'sharp right'**
  String get navDirSharpRight;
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
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
