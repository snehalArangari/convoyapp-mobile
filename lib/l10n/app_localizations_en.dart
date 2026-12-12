// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ConvoyApp';

  @override
  String get splashTagline => 'Ride together. Talk together.';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonSave => 'Save';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get loginTitle => 'Your phone number';

  @override
  String get loginSubtitle => 'We\'ll send a 6-digit code by SMS.';

  @override
  String get loginCountry => 'Country code';

  @override
  String get loginPhoneLabel => 'Mobile number';

  @override
  String get loginPhoneHint => '98765 43210';

  @override
  String get loginPhoneInvalid => 'Enter a valid mobile number';

  @override
  String get loginSendCode => 'Send code';

  @override
  String get loginSessionExpired =>
      'Your session expired. Please log in again.';

  @override
  String get otpTitle => 'Enter the code';

  @override
  String otpSentTo(String phone) {
    return 'Sent to $phone';
  }

  @override
  String get otpChangeNumber => 'Change number';

  @override
  String get otpVerify => 'Verify';

  @override
  String otpResendIn(int seconds) {
    return 'Resend code in ${seconds}s';
  }

  @override
  String get otpResend => 'Resend code';

  @override
  String get otpResent => 'A new code is on its way.';

  @override
  String get otpFieldLabel => '6-digit code';

  @override
  String otpDigitLabel(int index) {
    return 'Digit $index of 6';
  }

  @override
  String get profileTitle => 'Set up your profile';

  @override
  String get profileSubtitle => 'Your group sees this on the map.';

  @override
  String get profileName => 'Your name';

  @override
  String get profileNameRequired => 'Please enter your name';

  @override
  String get profileVehicleType => 'Vehicle';

  @override
  String get profileBike => 'Bike';

  @override
  String get profileCar => 'Car';

  @override
  String get profileVehicleLabel => 'Vehicle (optional)';

  @override
  String get profileVehicleLabelHint => 'e.g. Black Royal Enfield';

  @override
  String get profileColor => 'Your colour on the map';

  @override
  String profileColorOption(int index) {
    return 'Colour $index';
  }

  @override
  String get profileSaved => 'Profile saved';

  @override
  String homeGreeting(String name) {
    return 'Hi $name';
  }

  @override
  String get homeActiveTrip => 'Trip in progress';

  @override
  String get homeResumeTrip => 'Resume trip';

  @override
  String get homeTripDetails => 'Details';

  @override
  String homeMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count riders',
      one: '1 rider',
    );
    return '$_temp0';
  }

  @override
  String get homeCreateTrip => 'Create trip';

  @override
  String get homeJoinTrip => 'Join with code';

  @override
  String get homeHistory => 'Past trips';

  @override
  String get homeHistoryEmpty => 'Your finished trips will appear here.';

  @override
  String get homeLoadMore => 'Load more';

  @override
  String get homeSettings => 'Settings';

  @override
  String get homeLogout => 'Log out';

  @override
  String get homeNoDestination => 'No destination';

  @override
  String homeTripEndedOn(String date) {
    return 'Ended $date';
  }

  @override
  String get createTitle => 'Create trip';

  @override
  String get createName => 'Trip name';

  @override
  String get createNameHint => 'e.g. Sunday ride to Lonavala';

  @override
  String get createNameRequired => 'Please give the trip a name';

  @override
  String get createDestination => 'Destination (optional)';

  @override
  String get createPickOnMap => 'Pick on map';

  @override
  String get createChangeDestination => 'Change destination';

  @override
  String get createClearDestination => 'Remove destination';

  @override
  String get createSubmit => 'Create trip';

  @override
  String get createdTitle => 'Trip created';

  @override
  String get createdShareHint =>
      'Share this code with your group so they can join.';

  @override
  String createdCodeLabel(String code) {
    return 'Join code $code';
  }

  @override
  String get copyCode => 'Copy code';

  @override
  String get codeCopied => 'Code copied';

  @override
  String get shareCode => 'Share';

  @override
  String shareMessage(String trip, String code) {
    return 'Join my ride \"$trip\" on ConvoyApp! Open the app, tap \"Join with code\" and enter $code.';
  }

  @override
  String get shareSubject => 'Join my ConvoyApp ride';

  @override
  String get openTrip => 'Open trip';

  @override
  String get joinTitle => 'Join a trip';

  @override
  String get joinSubtitle => 'Enter the 6-character code from the trip owner.';

  @override
  String get joinCodeLabel => 'Trip code';

  @override
  String get joinConfusableHint =>
      'Codes never contain O, 0, I or 1. Try a similar letter or number.';

  @override
  String get joinSubmit => 'Join trip';

  @override
  String get pickerTitle => 'Pick destination';

  @override
  String get pickerHint =>
      'Search above, or move the map so the red pin is on your destination. The blue dot is you.';

  @override
  String get pickerSearchHint => 'Search a place, e.g. Lonavala';

  @override
  String get pickerClearSearch => 'Clear search';

  @override
  String get pickerSearchFailed =>
      'Search failed. Check your internet and try again.';

  @override
  String get pickerNoResults =>
      'No places found. Try another spelling, or move the map instead.';

  @override
  String get pickerMyLocation => 'Show my location';

  @override
  String get pickerYouAreHere => 'You are here';

  @override
  String get pickerLocationBlocked =>
      'Location is blocked for ConvoyApp. Allow it in Settings to see where you are.';

  @override
  String get pickerGpsOff => 'Turn on location (GPS) to see where you are.';

  @override
  String get pickerNoFix =>
      'Couldn\'t find your location yet. Go near a window or outside and try again.';

  @override
  String get pickerName => 'Destination name';

  @override
  String get pickerNameHint => 'Shown to the riders, e.g. Lonavala';

  @override
  String get pickerUse => 'Use this place';

  @override
  String get detailsTitle => 'Trip';

  @override
  String get detailsCode => 'Code';

  @override
  String get detailsDestination => 'Destination';

  @override
  String get detailsMembers => 'Riders';

  @override
  String get detailsOwner => 'Owner';

  @override
  String get detailsYou => 'You';

  @override
  String get detailsOpenLiveMap => 'Open live map';

  @override
  String get detailsEnded => 'This trip has ended.';

  @override
  String get detailsLeave => 'Leave trip';

  @override
  String get detailsEnd => 'End trip for everyone';

  @override
  String get detailsRemove => 'Remove from trip';

  @override
  String get detailsEditDestination => 'Change destination';

  @override
  String get confirmLeaveTitle => 'Leave this trip?';

  @override
  String get confirmLeaveBody =>
      'You will stop sharing your location with the group.';

  @override
  String get confirmLeaveOwnerBody =>
      'You are the owner. Ownership passes to the rider who joined earliest.';

  @override
  String get confirmEndTitle => 'End the trip for everyone?';

  @override
  String get confirmEndBody =>
      'Everyone stops sharing location and the trip moves to history. This cannot be undone.';

  @override
  String confirmRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get confirmRemoveBody =>
      'They will be disconnected from the map and voice immediately.';

  @override
  String get tripLeft => 'You left the trip';

  @override
  String get tripEnded => 'Trip ended';

  @override
  String get memberRemoved => 'Rider removed';

  @override
  String get destinationUpdated => 'Destination updated';

  @override
  String get unnamedRider => 'Rider';

  @override
  String get liveConnecting => 'Connecting';

  @override
  String get liveConnected => 'Connected';

  @override
  String get liveReconnecting => 'Reconnecting';

  @override
  String get liveOffline => 'Offline';

  @override
  String get liveClosed => 'Disconnected';

  @override
  String liveRiders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count riders',
      one: '1 rider',
    );
    return '$_temp0';
  }

  @override
  String get liveFitAll => 'Show everyone';

  @override
  String get liveFollowMe => 'Follow me';

  @override
  String get liveStopFollowing => 'Stop following me';

  @override
  String get liveYou => 'You';

  @override
  String get liveSpeaking => 'Speaking';

  @override
  String get liveWaitingForLocation => 'No location yet';

  @override
  String liveAway(String distance) {
    return '$distance away';
  }

  @override
  String liveSpeed(int speed) {
    return '$speed km/h';
  }

  @override
  String liveBattery(int percent) {
    return 'Battery $percent%';
  }

  @override
  String get liveStatusOnline => 'Online';

  @override
  String get liveStatusStale => 'Signal weak';

  @override
  String get liveStatusOffline => 'Offline';

  @override
  String liveLastSeen(String time) {
    return 'Last seen $time';
  }

  @override
  String get relJustNow => 'just now';

  @override
  String relSecondsAgo(int n) {
    return '$n s ago';
  }

  @override
  String relMinutesAgo(int n) {
    return '$n min ago';
  }

  @override
  String relHoursAgo(int n) {
    return '$n h ago';
  }

  @override
  String get liveDestination => 'Destination';

  @override
  String get liveConnectingToGroup => 'Connecting to your group…';

  @override
  String get liveMenu => 'Trip menu';

  @override
  String get liveShareCode => 'Share trip code';

  @override
  String get liveTripDetails => 'Trip details';

  @override
  String get liveSettings => 'Settings';

  @override
  String get liveTripEndedMessage => 'The trip has ended.';

  @override
  String get liveRemovedMessage => 'You were removed from the trip.';

  @override
  String get liveLeftMessage => 'You left the trip.';

  @override
  String get liveNotMemberMessage => 'You are no longer part of this trip.';

  @override
  String get liveSessionExpiredMessage =>
      'Your session expired. Please log in again.';

  @override
  String get trackingNotificationTitle => 'Sharing your location';

  @override
  String trackingNotificationText(String trip) {
    return 'ConvoyApp is sharing your location with $trip';
  }

  @override
  String get trackingStop => 'Stop';

  @override
  String get trackingOffBanner => 'Your location is not being shared.';

  @override
  String get trackingPausedBanner => 'Location sharing is paused.';

  @override
  String get trackingGpsOffBanner => 'Location (GPS) is switched off.';

  @override
  String get trackingFix => 'Fix';

  @override
  String get trackingResume => 'Resume';

  @override
  String get trackingTurnOnGps => 'Turn on';

  @override
  String get trackingNoBackgroundService =>
      'Sharing stops when the app is closed: background service unavailable.';

  @override
  String get setupTitle => 'Share your location';

  @override
  String get setupIntro =>
      'So your group can see you on the map, ConvoyApp needs a few permissions. You stay in control: sharing stops when you leave or end the trip, or tap Stop in the notification.';

  @override
  String get setupLocationTitle => 'Location';

  @override
  String get setupLocationBody =>
      'Required. Shows your position to the riders in this trip only.';

  @override
  String get setupBackgroundTitle => 'Allow all the time';

  @override
  String get setupBackgroundBody =>
      'Recommended. Keeps sharing working with the screen locked or the phone in your pocket. On the next screen choose \"Allow all the time\".';

  @override
  String get setupNotificationsTitle => 'Notifications';

  @override
  String get setupNotificationsBody =>
      'Shows a notification while you share, with a Stop button.';

  @override
  String get setupGpsTitle => 'Location services';

  @override
  String get setupGpsBody => 'Your phone\'s location (GPS) must be on.';

  @override
  String get setupAllow => 'Allow';

  @override
  String get setupOpenSettings => 'Open settings';

  @override
  String get setupTurnOn => 'Turn on';

  @override
  String get setupDone => 'Done';

  @override
  String get setupDeniedForever =>
      'Blocked. Allow it in App settings > Permissions.';

  @override
  String get setupStart => 'Start sharing';

  @override
  String get setupNotNow => 'Not now';

  @override
  String get pttHoldToTalk => 'Hold to talk';

  @override
  String get pttTapToTalk => 'Tap to talk';

  @override
  String get pttTapToStop => 'Tap to stop';

  @override
  String get pttTalking => 'Talking…';

  @override
  String get pttConnecting => 'Connecting voice…';

  @override
  String get pttMutedByOwner => 'Muted by the trip owner';

  @override
  String get pttUnavailable => 'Voice unavailable';

  @override
  String get pttRetry => 'Retry';

  @override
  String get pttAllowMic => 'Allow microphone to talk';

  @override
  String get pttDisabled => 'Voice is off for this trip';

  @override
  String get pttEnded => 'Voice has ended';

  @override
  String pttFloorBusy(String name) {
    return '$name is talking';
  }

  @override
  String get pttButtonLabel => 'Push to talk';

  @override
  String get micRationaleTitle => 'Talk to your group';

  @override
  String get micRationaleBody =>
      'ConvoyApp uses the microphone only while you hold the talk button. Your voice goes to the riders in this trip only.';

  @override
  String get micRationaleAllow => 'Allow microphone';

  @override
  String get audioRouteTitle => 'Play voice through';

  @override
  String get audioRouteButton => 'Audio output';

  @override
  String get routeSpeaker => 'Speaker';

  @override
  String get routeEarpiece => 'Phone earpiece';

  @override
  String get routeBluetooth => 'Bluetooth headset';

  @override
  String get routeWired => 'Wired headset';

  @override
  String alertLeftBehind(String name, String distance) {
    return '$name is $distance behind';
  }

  @override
  String alertLeftBehindNoDistance(String name) {
    return '$name is falling behind';
  }

  @override
  String alertBackOnTrack(String name) {
    return '$name is back with the group';
  }

  @override
  String alertStopped(String name) {
    return '$name has stopped while the group is moving';
  }

  @override
  String alertLowBattery(String name, int percent) {
    return '$name\'s battery is low ($percent%)';
  }

  @override
  String alertLowBatteryNoPercent(String name) {
    return '$name\'s battery is low';
  }

  @override
  String alertGeneric(String name, String message) {
    return '$name: $message';
  }

  @override
  String get alertDismiss => 'Dismiss';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsProfile => 'Profile';

  @override
  String get settingsEditProfile => 'Edit profile';

  @override
  String get settingsEditProfileTitle => 'Edit profile';

  @override
  String get settingsRide => 'While riding';

  @override
  String get settingsKeepAwake => 'Keep screen on during a trip';

  @override
  String get settingsKeepAwakeHint =>
      'Uses more battery; handy with a phone mount.';

  @override
  String get settingsToggleTalk => 'Tap to talk (instead of hold)';

  @override
  String get settingsToggleTalkHint =>
      'Tap once to start talking and again to stop.';

  @override
  String get settingsPermissions => 'Permissions';

  @override
  String get settingsPermissionsHint =>
      'Fix anything that is not green so sharing and voice keep working.';

  @override
  String get permLocation => 'Location';

  @override
  String get permBackground => 'Location all the time';

  @override
  String get permNotifications => 'Notifications';

  @override
  String get permMicrophone => 'Microphone';

  @override
  String get permBluetooth => 'Bluetooth headsets';

  @override
  String get permBattery => 'Unrestricted battery';

  @override
  String get permGps => 'GPS switched on';

  @override
  String get permGranted => 'Allowed';

  @override
  String get permDenied => 'Not allowed';

  @override
  String get permBlocked => 'Blocked: open settings';

  @override
  String get permFix => 'Fix';

  @override
  String get settingsBatteryHelp => 'Battery saver help';

  @override
  String get settingsBatteryHelpHint =>
      'Stop your phone from closing ConvoyApp in your pocket.';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsMockMode => 'Mock mode: simulated server and riders';

  @override
  String get settingsLogout => 'Log out';

  @override
  String get settingsLogoutConfirmTitle => 'Log out?';

  @override
  String get settingsLogoutConfirmBody =>
      'Location sharing stops. You can log in again with your phone number.';

  @override
  String get batteryTitle => 'Keep ConvoyApp running';

  @override
  String get batteryIntro =>
      'Many phones close apps in the background to save battery. That stops location sharing and voice during a ride. Do these steps once before your first trip.';

  @override
  String get batteryStep1Title => '1. Allow unrestricted battery';

  @override
  String get batteryStep1Body =>
      'Lets Android keep ConvoyApp running in your pocket.';

  @override
  String get batteryAllow => 'Allow';

  @override
  String get batteryAllowed => 'Done';

  @override
  String get batteryStep2Title => '2. Phone-specific settings';

  @override
  String get batteryStep2Body =>
      'Find your phone brand below and follow the steps.';

  @override
  String get batteryStep3Title => '3. Lock the app in Recents';

  @override
  String get batteryStep3Body =>
      'Open the Recent apps screen, then long-press or pull down on ConvoyApp and choose the lock icon. Swiping it away stops sharing.';

  @override
  String get batteryMoreInfo => 'More details for your phone';

  @override
  String get batteryVivo => 'Vivo / iQOO';

  @override
  String get batteryVivoSteps =>
      'Settings > Battery > Background power consumption management > ConvoyApp > Allow.\nSettings > Apps & permissions > Permission management > Autostart > ConvoyApp ON (on some versions: i Manager > App manager > Autostart manager).\nSettings > Battery > turn off Power saving mode during rides.';

  @override
  String get batteryXiaomi => 'Xiaomi / Redmi / POCO';

  @override
  String get batteryXiaomiSteps =>
      'Settings > Apps > Manage apps > ConvoyApp > Autostart ON.\nSame screen > Battery saver > No restrictions.\nSettings > Battery > turn off Battery saver during rides.';

  @override
  String get batteryOppo => 'Oppo / Realme / OnePlus';

  @override
  String get batteryOppoSteps =>
      'Settings > Battery > App battery management (or More settings > Optimise battery use) > ConvoyApp > Allow background activity / Don\'t optimise.\nSettings > Apps > ConvoyApp > Auto launch ON.';

  @override
  String get batterySamsung => 'Samsung';

  @override
  String get batterySamsungSteps =>
      'Settings > Apps > ConvoyApp > Battery > Unrestricted.\nSettings > Battery > Background usage limits > make sure ConvoyApp is not in Sleeping or Deep sleeping apps.';

  @override
  String get batteryOther => 'Other phones';

  @override
  String get batteryOtherSteps =>
      'Settings > Apps > ConvoyApp > Battery > Unrestricted (or Don\'t optimise).\nTurn off battery saver during rides.';

  @override
  String liveFocusRider(String name) {
    return 'Show $name on the map';
  }

  @override
  String get errorNoInternet =>
      'No internet connection. Check your network and try again.';

  @override
  String get errorTimeout => 'The server is taking too long. Try again.';

  @override
  String get errorServer =>
      'Something went wrong on our side. Try again in a moment.';

  @override
  String get errorRateLimited => 'Too many attempts. Please wait a moment.';

  @override
  String get errorSessionExpired =>
      'Your session expired. Please log in again.';

  @override
  String get errorForbidden => 'You don\'t have access to this.';

  @override
  String get errorNotFound => 'Not found.';

  @override
  String get errorValidation => 'Please check what you entered.';

  @override
  String get errorUnexpected => 'Something went wrong. Try again.';

  @override
  String errorOtpRateLimited(int minutes) {
    return 'Too many code requests. Try again in $minutes min.';
  }

  @override
  String errorOtpBlocked(int minutes) {
    return 'Too many wrong codes. Try again in $minutes min.';
  }

  @override
  String get errorOtpWrong => 'That code is not correct.';

  @override
  String errorOtpWrongAttempts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attempts left',
      one: '1 attempt left',
    );
    return 'That code is not correct. $_temp0.';
  }

  @override
  String get errorOtpExpired => 'This code has expired. Request a new one.';

  @override
  String get errorTripNotFound =>
      'No trip found with this code. Check it and try again.';

  @override
  String get errorTripEnded => 'This trip has already ended.';

  @override
  String get errorAlreadyMember => 'You are already in this trip.';

  @override
  String get errorAlreadyInActiveTrip =>
      'You are already in an active trip. Leave it before joining or creating another.';

  @override
  String errorTripFull(int max) {
    return 'This trip is full ($max riders).';
  }

  @override
  String get errorNotTripMember => 'You are not a member of this trip.';

  @override
  String get errorNotTripOwner => 'Only the trip owner can do this.';

  @override
  String get errorCannotRemoveSelf =>
      'You can\'t remove yourself. Leave or end the trip instead.';

  @override
  String get errorMemberNotFound => 'This rider is no longer in the trip.';

  @override
  String get navShowDirections => 'Show directions';

  @override
  String get navHideDirections => 'Hide directions';

  @override
  String get navFindingRoute => 'Finding the route…';

  @override
  String get navRerouting => 'Off route. Finding a new route…';

  @override
  String get navWaitingForLocation =>
      'Directions start when your location is found…';

  @override
  String get navFailed => 'Couldn\'t get directions. Check your internet.';

  @override
  String get navNoRoute => 'No road route found to the destination.';

  @override
  String get navRetry => 'Retry';

  @override
  String navArrived(String destination) {
    return 'You have arrived at $destination';
  }

  @override
  String navSummary(String distance, String duration, String time) {
    return '$distance · $duration · arrive $time';
  }

  @override
  String get navShowSteps => 'Show all turns';

  @override
  String navStepsTitle(String destination) {
    return 'Directions to $destination';
  }

  @override
  String get navCredit =>
      'Routes by OSRM using OpenStreetMap data. Always follow road signs and traffic rules.';

  @override
  String get navStart => 'Start riding';

  @override
  String navStartOnto(String road) {
    return 'Start on $road';
  }

  @override
  String navArrive(String destination) {
    return 'Arrive at $destination';
  }

  @override
  String navTurn(String direction) {
    return 'Turn $direction';
  }

  @override
  String navTurnOnto(String direction, String road) {
    return 'Turn $direction onto $road';
  }

  @override
  String get navContinue => 'Continue straight';

  @override
  String navContinueOnto(String road) {
    return 'Continue on $road';
  }

  @override
  String navKeep(String direction) {
    return 'Keep $direction';
  }

  @override
  String navKeepOnto(String direction, String road) {
    return 'Keep $direction onto $road';
  }

  @override
  String get navRoundabout => 'Enter the roundabout';

  @override
  String navRoundaboutOnto(String road) {
    return 'At the roundabout, exit onto $road';
  }

  @override
  String navRoundaboutExit(int exit) {
    return 'At the roundabout, take exit $exit';
  }

  @override
  String navRoundaboutExitOnto(int exit, String road) {
    return 'At the roundabout, take exit $exit onto $road';
  }

  @override
  String get navUturn => 'Make a U-turn';

  @override
  String get navMerge => 'Merge';

  @override
  String navMergeOnto(String road) {
    return 'Merge onto $road';
  }

  @override
  String get navRampOn => 'Take the ramp';

  @override
  String navRampOnOnto(String road) {
    return 'Take the ramp onto $road';
  }

  @override
  String get navRampOff => 'Take the exit';

  @override
  String navRampOffOnto(String road) {
    return 'Take the exit to $road';
  }

  @override
  String get navDirStraight => 'straight';

  @override
  String get navDirSlightLeft => 'slightly left';

  @override
  String get navDirLeft => 'left';

  @override
  String get navDirSharpLeft => 'sharp left';

  @override
  String get navDirSlightRight => 'slightly right';

  @override
  String get navDirRight => 'right';

  @override
  String get navDirSharpRight => 'sharp right';
}
