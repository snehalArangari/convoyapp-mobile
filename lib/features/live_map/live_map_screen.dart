import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/error/error_text.dart';
import '../../core/logging/app_logger.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/member_avatar.dart';
import '../../data/ws/live_socket.dart';
import '../../domain/entities/trip.dart';
import '../../l10n/app_localizations.dart';
import '../../router.dart';
import '../auth/auth_controller.dart';
import '../directions/directions_banner.dart';
import '../directions/directions_controller.dart';
import '../live/live_state.dart';
import '../live/live_trip_controller.dart';
import '../settings/settings_providers.dart';
import '../tracking/tracking_banner.dart';
import '../tracking/tracking_controller.dart';
import '../tracking/tracking_setup_screen.dart';
import '../trip/trip_providers.dart';
import '../trip/trip_share.dart';
import '../voice/audio_route_sheet.dart';
import '../voice/push_to_talk_button.dart';
import '../voice/voice_controller.dart';
import 'alert_banner.dart';
import 'connection_chip.dart';
import 'map_camera.dart';
import 'map_tiles.dart';
import 'member_sheet.dart';
import 'member_view.dart';
import 'rider_marker.dart';

/// The main screen during a trip: everyone on one map, the riders sheet, and the trip menu.
class LiveMapScreen extends ConsumerStatefulWidget {
  const LiveMapScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends ConsumerState<LiveMapScreen> with WidgetsBindingObserver {
  final MapController _map = MapController();
  bool _mapReady = false;
  bool _follow = false;
  bool _fittedOnce = false;
  bool _leaving = false;
  String? _selected;
  int _pulsePhase = 0;
  Timer? _pulseTimer;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (ref.read(keepScreenAwakeProvider)) {
      unawaited(WakelockPlus.enable().catchError((Object e) => AppLogger.w('map', 'wakelock failed', e)));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _ensureTracking(openSetupIfNeeded: true);
      // voice joins after location so its permission prompts do not stack on top of each other
      if (mounted) {
        await ref.read(voiceControllerProvider(widget.tripId).notifier).connect();
      }
    });
    // refresh "last seen 2 min ago" labels
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // an incoming call, the notification shade or the home button: never leave the microphone open
    if (state != AppLifecycleState.resumed) {
      unawaited(ref.read(voiceControllerProvider(widget.tripId).notifier).stopTalking());
    }
  }

  Future<void> _allowMicrophone() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: l10n.micRationaleTitle,
      body: l10n.micRationaleBody,
      confirmLabel: l10n.micRationaleAllow,
    );
    if (ok && mounted) {
      await ref.read(voiceControllerProvider(widget.tripId).notifier).requestMicrophoneAndConnect();
    }
  }

  Future<void> _chooseAudioRoute(VoiceState voice) async {
    final notifier = ref.read(voiceControllerProvider(widget.tripId).notifier);
    await notifier.refreshRoutes();
    if (!mounted) {
      return;
    }
    final current = ref.read(voiceControllerProvider(widget.tripId));
    final picked = await showAudioRouteSheet(context, routes: current.routes, current: current.route);
    if (picked != null) {
      await notifier.setRoute(picked);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseTimer?.cancel();
    _clockTimer?.cancel();
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    _map.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ tracking

  TrackingTexts _texts(AppLocalizations l10n) {
    final tripName = ref.read(tripDetailsProvider(widget.tripId)).value?.name ?? l10n.appTitle;
    return TrackingTexts(
      title: l10n.trackingNotificationTitle,
      text: l10n.trackingNotificationText(tripName),
      stopLabel: l10n.trackingStop,
    );
  }

  /// Starts sharing this phone's location; walks the user through permissions the first time.
  Future<void> _ensureTracking({bool openSetupIfNeeded = false}) async {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final tracking = ref.read(trackingControllerProvider.notifier);
    var phase = await tracking.start(tripId: widget.tripId, texts: _texts(l10n));
    if ((phase == TrackingPhase.needsPermission || phase == TrackingPhase.gpsOff) && openSetupIfNeeded && mounted) {
      final ready = await Navigator.of(context)
          .push<bool>(MaterialPageRoute(builder: (_) => const TrackingSetupScreen(), fullscreenDialog: true));
      if ((ready ?? false) && mounted) {
        phase = await tracking.start(tripId: widget.tripId, texts: _texts(l10n));
      }
    }
  }

  // ------------------------------------------------------------------ camera

  /// Moves the camera (keeps the zoom when [zoom] is null). Ignored until the map has a size.
  void _moveTo(LatLng target, [double? zoom]) {
    if (!_mapReady) {
      return;
    }
    try {
      _map.move(target, zoom ?? _map.camera.zoom);
    } on Object catch (e) {
      AppLogger.d('map', 'camera move failed: $e');
    }
  }

  /// Room for the top bar / banners and the riders sheet, so nobody hides behind them.
  EdgeInsets _fitPadding() {
    final media = MediaQuery.of(context);
    return EdgeInsets.fromLTRB(48, media.padding.top + 140, 48, media.size.height * 0.26 + 40);
  }

  void _fitAll(LiveTripState live, Trip? trip) {
    if (!_mapReady) {
      return;
    }
    final points = [
      for (final m in live.members.values)
        if (m.position != null) m.position!,
    ];
    final bounds = MapFraming.boundsOf(points);
    if (bounds != null) {
      try {
        _map.fitCamera(CameraFit.bounds(bounds: bounds, padding: _fitPadding(), maxZoom: 16));
      } on Object catch (e) {
        AppLogger.d('map', 'fit failed: $e');
      }
    } else if (trip != null && trip.destination.hasPosition) {
      // nobody on the map yet: show the destination
      _moveTo(LatLng(trip.destination.lat!, trip.destination.lng!), 11);
    }
  }

  Future<void> _focus(MemberView view) async {
    setState(() {
      _selected = view.member.userId;
      _follow = view.isMe;
    });
    final p = view.member.position;
    if (p != null) {
      _moveTo(MapFraming.toLatLng(p), 15);
    } else {
      showMessage(context, AppLocalizations.of(context).liveWaitingForLocation);
    }
  }

  // ------------------------------------------------------------------ markers

  List<Marker> _buildMarkers(List<MemberView> views, Trip? trip, AppLocalizations l10n, DateTime now) {
    final markers = <Marker>[];
    final d = trip?.destination;
    if (d != null && d.hasPosition) {
      markers.add(
        Marker(
          key: const ValueKey('destination'),
          point: LatLng(d.lat!, d.lng!),
          width: 160,
          height: 84,
          alignment: _DestinationMarker.alignment,
          child: _DestinationMarker(name: d.name ?? l10n.liveDestination),
        ),
      );
    }
    // later = drawn on top: faded riders first, me last
    int layer(MemberView v) => v.isMe ? 3 : (v.member.speaking ? 2 : (v.isFaded ? 0 : 1));
    final ordered = [...views.where((v) => v.member.position != null)]..sort((a, b) => layer(a).compareTo(layer(b)));
    for (final v in ordered) {
      final m = v.member;
      final name = v.isMe ? l10n.liveYou : (m.name ?? l10n.unnamedRider);
      final spec = MarkerSpec(
        colorHex: m.avatarColor,
        initials: MemberAvatar.initials(m.name),
        label: v.isFaded ? '$name · ${relativeAgo(l10n, m.lastUpdate, now)}' : name,
        vehicleType: m.vehicleType,
        headingBucket: v.isFaded ? null : MarkerSpec.bucketOf(m.heading, m.speed),
        faded: v.isFaded,
        speakingPhase: m.speaking ? _pulsePhase : null,
        isMe: v.isMe,
      );
      markers.add(
        Marker(
          key: ValueKey('rider-${m.userId}'),
          point: MapFraming.toLatLng(m.position!),
          width: RiderMarker.width,
          height: RiderMarker.height,
          alignment: RiderMarker.alignment,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(_focus(v)),
            child: Semantics(
              button: true,
              label: l10n.liveFocusRider(name),
              child: RiderMarker(spec: spec),
            ),
          ),
        ),
      );
    }
    return markers;
  }

  void _updatePulse(bool anyoneSpeaking) {
    if (anyoneSpeaking && _pulseTimer == null) {
      _pulseTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
        if (mounted) {
          setState(() => _pulsePhase = 1 - _pulsePhase);
        }
      });
    } else if (!anyoneSpeaking && _pulseTimer != null) {
      _pulseTimer!.cancel();
      _pulseTimer = null;
    }
  }

  // ------------------------------------------------------------------ actions

  void _leaveMap(String message) {
    if (_leaving || !mounted) {
      return;
    }
    _leaving = true;
    showMessage(context, message);
    context.go(AppRoutes.home);
  }

  Future<void> _runAction(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    try {
      await action();
    } on Object catch (e) {
      if (mounted) {
        showMessage(context, ErrorText.of(l10n, e));
      }
    }
  }

  Future<void> _onMenu(String action, Trip trip, bool isOwner) async {
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(tripActionsProvider);
    switch (action) {
      case 'share':
        await TripShare.share(context, tripName: trip.name, code: trip.code);
      case 'details':
        await context.push(AppRoutes.tripDetailsOf(trip.id));
      case 'destination':
        final picked = await context.push<Destination>(AppRoutes.pickDestination, extra: trip.destination);
        if (picked != null && picked.hasPosition && mounted) {
          await _runAction(() async {
            await actions.updateDestination(
              trip.id,
              picked.name == null ? Destination(name: l10n.liveDestination, lat: picked.lat, lng: picked.lng) : picked,
            );
            if (mounted) {
              showMessage(context, l10n.destinationUpdated);
            }
          });
        }
      case 'leave':
        final ok = await confirmAction(
          context,
          title: l10n.confirmLeaveTitle,
          body: isOwner ? l10n.confirmLeaveOwnerBody : l10n.confirmLeaveBody,
          confirmLabel: l10n.detailsLeave,
          destructive: true,
        );
        if (ok && mounted) {
          await _runAction(() async {
            await actions.leave(trip.id);
            _leaveMap(l10n.liveLeftMessage);
          });
        }
      case 'end':
        final ok = await confirmAction(
          context,
          title: l10n.confirmEndTitle,
          body: l10n.confirmEndBody,
          confirmLabel: l10n.detailsEnd,
          destructive: true,
        );
        if (ok && mounted) {
          await _runAction(() async {
            await actions.end(trip.id);
            _leaveMap(l10n.liveTripEndedMessage);
          });
        }
      case 'settings':
        await context.push(AppRoutes.settings);
    }
  }

  Future<void> _removeMember(MemberView v, Trip trip) async {
    final l10n = AppLocalizations.of(context);
    final name = v.member.name ?? l10n.unnamedRider;
    final ok = await confirmAction(
      context,
      title: l10n.confirmRemoveTitle(name),
      body: l10n.confirmRemoveBody,
      confirmLabel: l10n.detailsRemove,
      destructive: true,
    );
    if (ok && mounted) {
      await _runAction(() async {
        await ref.read(tripActionsProvider).removeMember(trip.id, v.member.userId);
        if (mounted) {
          showMessage(context, l10n.memberRemoved);
        }
      });
    }
  }

  String _terminalMessage(AppLocalizations l10n, LiveTerminalReason reason) => switch (reason) {
    LiveTerminalReason.tripEnded => l10n.liveTripEndedMessage,
    LiveTerminalReason.removed => l10n.liveRemovedMessage,
    LiveTerminalReason.left => l10n.liveLeftMessage,
    LiveTerminalReason.notMember => l10n.liveNotMemberMessage,
    LiveTerminalReason.sessionExpired => l10n.liveSessionExpiredMessage,
    LiveTerminalReason.stopped => '',
  };

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final provider = liveTripProvider(widget.tripId);
    final live = ref.watch(provider);
    final trip = ref.watch(tripDetailsProvider(widget.tripId)).value;
    final me = ref.watch(authControllerProvider).user?.id;
    final isOwner = trip?.isOwnedBy(me) ?? false;
    final now = DateTime.now().toUtc();
    final tracking = ref.watch(trackingControllerProvider);
    final voice = ref.watch(voiceControllerProvider(widget.tripId));
    final voiceNotifier = ref.read(voiceControllerProvider(widget.tripId).notifier);
    final toggleMode = ref.watch(toggleTalkModeProvider);
    ref.listen(keepScreenAwakeProvider, (_, keepAwake) {
      unawaited((keepAwake ? WakelockPlus.enable() : WakelockPlus.disable()).catchError((Object _) {}));
    });

    ref.listen(provider.select((s) => s.terminal), (_, reason) {
      if (reason != null && reason != LiveTerminalReason.stopped) {
        ref.invalidate(activeTripProvider);
        _leaveMap(_terminalMessage(l10n, reason));
      }
    });
    ref.listen(provider.select((s) => s.hasSnapshot), (_, has) {
      if (has && !_fittedOnce) {
        _fittedOnce = true;
        _fitAll(ref.read(provider), trip);
      }
    });
    ref.listen(provider.select((s) => me == null ? null : s.members[me]?.position), (_, pos) {
      if (_follow && pos != null) {
        _moveTo(MapFraming.toLatLng(pos));
      }
    });

    // speaking = LiveKit's active speakers (instant) OR the server's SPEAKING_* events (fallback)
    final members = [
      for (final m in live.members.values)
        voice.activeSpeakers.contains(m.userId) && !m.speaking ? m.copyWith(speaking: true) : m,
    ];
    final views = MemberView.build(members, me);
    _updatePulse(members.any((m) => m.speaking));
    final floorHolderId = voice.exclusiveTalk
        ? (voice.floorBusyBy ?? (live.floor != null && live.floor!.userId != me ? live.floor!.userId : null))
        : null;
    final floorHolderName = floorHolderId == null ? null : (live.members[floorHolderId]?.name ?? l10n.unnamedRider);
    final dark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final directions = ref.watch(directionsControllerProvider(widget.tripId));
    final directionsNotifier = ref.read(directionsControllerProvider(widget.tripId).notifier);
    final hasDestination = trip?.destination.hasPosition ?? false;
    final destinationName = trip?.destination.name ?? l10n.liveDestination;

    return Scaffold(
      body: Stack(
        children: [
          Listener(
            // any finger on the map means the user wants to look around: stop following
            onPointerDown: (_) {
              if (_follow) {
                setState(() => _follow = false);
              }
            },
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: MapFraming.fallbackCenter,
                initialZoom: MapFraming.fallbackZoom,
                minZoom: 3,
                maxZoom: 19,
                // no rotation: north stays up, like a paper map
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onMapReady: () {
                  _mapReady = true;
                  if (live.hasSnapshot && !_fittedOnce) {
                    _fittedOnce = true;
                    _fitAll(live, trip);
                  }
                },
              ),
              children: [
                osmTileLayer(dark: dark),
                if (directions.hasGuidance) _routeLayer(directions),
                MarkerLayer(markers: _buildMarkers(views, trip, l10n, now)),
              ],
            ),
          ),

          // ---- map data licence (OpenStreetMap), just above the riders sheet
          Positioned(left: AppSizes.gapS, bottom: media.size.height * 0.24 + 6, child: const OsmAttribution()),

          // ---- top bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.gapS),
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(AppSizes.radius),
                color: theme.colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                        onPressed: () => context.go(AppRoutes.home),
                        icon: const Icon(Icons.arrow_back),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              trip?.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(l10n.liveRiders(live.members.length), style: theme.textTheme.bodyLarge),
                          ],
                        ),
                      ),
                      ConnectionChip(link: live.link),
                      if (trip != null)
                        PopupMenuButton<String>(
                          tooltip: l10n.liveMenu,
                          icon: const Icon(Icons.more_vert),
                          iconSize: 28,
                          onSelected: (a) => unawaited(_onMenu(a, trip, isOwner)),
                          itemBuilder: (context) => [
                            _item('share', Icons.share, l10n.liveShareCode),
                            _item('details', Icons.info_outline, l10n.liveTripDetails),
                            if (isOwner) _item('destination', Icons.edit_location_alt, l10n.detailsEditDestination),
                            _item('settings', Icons.settings, l10n.liveSettings),
                            const PopupMenuDivider(),
                            _item('leave', Icons.logout, l10n.detailsLeave),
                            if (isOwner) _item('end', Icons.stop_circle, l10n.detailsEnd, destructive: true),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ---- banners: "you are not sharing", next turn, alerts; then the map buttons below them
          Positioned(
            left: AppSizes.gapS,
            right: AppSizes.gapS,
            top: media.padding.top + 84,
            child: Column(
              children: [
                TrackingBanner(state: tracking, onFix: () => unawaited(_ensureTracking(openSetupIfNeeded: true))),
                if (hasDestination && directions.enabled && directions.status != DirectionsStatus.noDestination) ...[
                  const SizedBox(height: AppSizes.gapS),
                  DirectionsBanner(
                    state: directions,
                    destinationName: destinationName,
                    now: DateTime.now(),
                    onRetry: directionsNotifier.retry,
                    onShowSteps: () {
                      final route = directions.route;
                      final progress = directions.progress;
                      if (route != null && progress != null) {
                        unawaited(
                          showDirectionsSteps(
                            context,
                            route: route,
                            progress: progress,
                            destinationName: destinationName,
                          ),
                        );
                      }
                    },
                  ),
                ],
                if (live.alerts.isNotEmpty) ...[
                  const SizedBox(height: AppSizes.gapS),
                  Builder(
                    builder: (context) {
                      final alert = live.alerts.last;
                      final rider = live.members[alert.userId];
                      final name = alert.userId == me ? l10n.liveYou : (rider?.name ?? l10n.unnamedRider);
                      return AlertBanner(
                        alert: alert,
                        text: alertText(l10n, alert, name: name, batteryPercent: rider?.batteryPercent),
                        onDismiss: () => ref.read(provider.notifier).dismissAlert(alert.id),
                        onTap: () {
                          ref.read(provider.notifier).dismissAlert(alert.id);
                          final view = views.where((v) => v.member.userId == alert.userId).firstOrNull;
                          if (view != null) {
                            unawaited(_focus(view));
                          }
                        },
                      );
                    },
                  ),
                ],
                // map buttons (always below the banners, so they never cover them)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSizes.gapM, right: AppSizes.gapM - AppSizes.gapS),
                    child: Column(
                      children: [
                        if (hasDestination) ...[
                          _MapButton(
                            key: const Key('directionsButton'),
                            icon: Icons.directions,
                            tooltip: directions.enabled ? l10n.navHideDirections : l10n.navShowDirections,
                            active: directions.enabled,
                            onPressed: () => directionsNotifier.setEnabled(enabled: !directions.enabled),
                          ),
                          const SizedBox(height: AppSizes.gapS),
                        ],
                        _MapButton(
                          key: const Key('fitAllButton'),
                          icon: Icons.zoom_out_map,
                          tooltip: l10n.liveFitAll,
                          onPressed: () {
                            setState(() => _follow = false);
                            _fitAll(live, trip);
                          },
                        ),
                        const SizedBox(height: AppSizes.gapS),
                        _MapButton(
                          key: const Key('followMeButton'),
                          icon: _follow ? Icons.my_location : Icons.location_searching,
                          tooltip: _follow ? l10n.liveStopFollowing : l10n.liveFollowMe,
                          active: _follow,
                          onPressed: () {
                            setState(() => _follow = !_follow);
                            final pos = me == null ? null : live.members[me]?.position;
                            if (_follow && pos != null) {
                              _moveTo(MapFraming.toLatLng(pos), 15);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ---- waiting for the first SNAPSHOT
          if (!live.hasSnapshot)
            Center(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSizes.gapL),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: AppSizes.gapM),
                      Text(l10n.liveConnectingToGroup, style: theme.textTheme.titleMedium),
                    ],
                  ),
                ),
              ),
            ),

          // ---- riders sheet
          DraggableScrollableSheet(
            initialChildSize: 0.24,
            minChildSize: 0.12,
            maxChildSize: 0.8,
            snap: true,
            builder: (context, scroll) => Material(
              elevation: 8,
              color: theme.colorScheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: MemberSheetContent(
                members: views,
                scrollController: scroll,
                now: now,
                selectedUserId: _selected,
                onTapMember: (v) => unawaited(_focus(v)),
                onLongPressMember: isOwner && trip != null
                    ? (v) {
                        if (!v.isMe) {
                          unawaited(_removeMember(v, trip));
                        }
                      }
                    : null,
              ),
            ),
          ),
          // ---- push-to-talk (bottom centre, above the sheet) + audio output
          Positioned(
            left: 0,
            right: 0,
            bottom: media.padding.bottom + AppSizes.gapM,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(width: AppSizes.mapFab + AppSizes.gapM),
                PushToTalkButton(
                  phase: voice.phase,
                  toggleMode: toggleMode,
                  floorBusyName: floorHolderName,
                  onStart: () => unawaited(voiceNotifier.startTalking()),
                  onStop: () => unawaited(voiceNotifier.stopTalking()),
                  onRetry: () => unawaited(voiceNotifier.retry()),
                  onAllowMicrophone: () => unawaited(_allowMicrophone()),
                ),
                const SizedBox(width: AppSizes.gapM),
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Opacity(
                    opacity: voice.isConnected ? 1 : 0,
                    child: _MapButton(
                      key: const Key('audioRouteButton'),
                      icon: audioRouteIcon(voice.route),
                      tooltip: l10n.audioRouteButton,
                      onPressed: voice.isConnected ? () => unawaited(_chooseAudioRoute(voice)) : () {},
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The road route still ahead: from where I am (snapped onto it) to the destination.
  PolylineLayer _routeLayer(DirectionsState directions) {
    final route = directions.route!;
    final progress = directions.progress!;
    final ahead = [
      MapFraming.toLatLng(progress.snapped),
      for (final p in route.points.skip(progress.segmentIndex + 1)) MapFraming.toLatLng(p),
    ];
    return PolylineLayer(
      polylines: [
        Polyline(
          points: ahead,
          strokeWidth: 7,
          color: const Color(0xFF1A73E8),
          borderStrokeWidth: 2,
          borderColor: const Color(0xFF0B47A1),
        ),
      ],
    );
  }

  PopupMenuItem<String> _item(String value, IconData icon, String label, {bool destructive = false}) {
    final color = destructive ? Theme.of(context).colorScheme.error : null;
    return PopupMenuItem(
      value: value,
      height: AppSizes.touchMin,
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: AppSizes.gapM),
          Text(label, style: TextStyle(color: color, fontSize: 17)),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? scheme.primary : scheme.surface,
        elevation: 4,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: AppSizes.mapFab,
            child: Icon(icon, size: 30, color: active ? scheme.onPrimary : scheme.onSurface, semanticLabel: tooltip),
          ),
        ),
      ),
    );
  }
}

/// Red pin with the destination name under it; the pin tip sits on the destination.
class _DestinationMarker extends StatelessWidget {
  const _DestinationMarker({required this.name});

  final String name;

  /// Pin tip = 44 px down in an 84 px tall box.
  static const alignment = Alignment(0, 1.0 - 2 * 44 / 84);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.location_pin, size: 44, color: Color(0xFFD32F2F)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xD9000000), borderRadius: BorderRadius.circular(10)),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}
