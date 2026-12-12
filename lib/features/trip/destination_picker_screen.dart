import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_sizes.dart';
import '../../core/utils/geo.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/entities/trip.dart';
import '../../l10n/app_localizations.dart';
import '../live_map/map_tiles.dart';
import '../tracking/device_sources.dart';
import '../tracking/permissions_service.dart';
import 'place_search.dart';

/// Destination picker: search a place by name (Photon) or move the map under the centre pin. Shows where I am.
/// Returns a [Destination] via `Navigator.pop` (or null when cancelled).
class DestinationPickerScreen extends ConsumerStatefulWidget {
  const DestinationPickerScreen({super.key, this.initial});

  final Destination? initial;

  @override
  ConsumerState<DestinationPickerScreen> createState() => _DestinationPickerScreenState();
}

class _DestinationPickerScreenState extends ConsumerState<DestinationPickerScreen> {
  /// Centre of India, zoomed out, when nothing better is known.
  static const _fallback = LatLng(20.5937, 78.9629);
  static const _debounce = Duration(milliseconds: 450);
  static const _minQuery = 3;

  final MapController _map = MapController();
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  late final TextEditingController _name;
  late LatLng _target;
  bool _mapReady = false;
  LatLng? _pendingMove;
  double _pendingZoom = 14;

  GeoPoint? _me;
  bool _locating = false;

  Timer? _debounceTimer;
  int _searchGeneration = 0;
  bool _searching = false;
  bool _searchFailed = false;
  List<PlaceResult>? _results;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _target = d != null && d.hasPosition ? LatLng(d.lat!, d.lng!) : _fallback;
    _name = TextEditingController(text: d?.name ?? '');
    _searchFocus.addListener(() {
      if (mounted) {
        setState(() {}); // hint card hides while typing
      }
    });
    // show where I am; centre on it only when there is no destination yet
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_locateMe(ask: false, center: !(d?.hasPosition ?? false))),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _name.dispose();
    _map.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ map

  void _moveTo(LatLng point, double zoom) {
    _target = point;
    if (!_mapReady) {
      _pendingMove = point;
      _pendingZoom = zoom;
      return;
    }
    try {
      _map.move(point, zoom);
    } on Object {
      _pendingMove = point; // not laid out yet: applied in onMapReady
      _pendingZoom = zoom;
    }
  }

  /// Finds my position. With [ask] (button tapped) it asks for the permission / GPS; on open it only looks if allowed.
  Future<void> _locateMe({required bool ask, required bool center}) async {
    if (_locating) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final permissions = ref.read(permissionsServiceProvider);
    setState(() => _locating = true);
    try {
      var snapshot = await permissions.check();
      var state = snapshot.of(AppPermission.location);
      if (state != PermState.granted) {
        if (!ask) {
          return;
        }
        if (state == PermState.permanentlyDenied) {
          if (mounted) {
            showMessage(context, l10n.pickerLocationBlocked);
          }
          return;
        }
        state = await permissions.request(AppPermission.location);
        if (state != PermState.granted) {
          return;
        }
        snapshot = await permissions.check();
      }
      if (!snapshot.gpsEnabled) {
        if (ask) {
          if (mounted) {
            showMessage(context, l10n.pickerGpsOff);
          }
          await permissions.openLocationSettings();
        }
        return;
      }
      final me = await ref.read(currentLocationProvider).current();
      if (!mounted) {
        return;
      }
      if (me == null) {
        if (ask) {
          showMessage(context, l10n.pickerNoFix);
        }
        return;
      }
      setState(() => _me = me);
      if (center) {
        _moveTo(LatLng(me.lat, me.lng), 15);
      }
    } finally {
      if (mounted) {
        setState(() => _locating = false);
      }
    }
  }

  // ------------------------------------------------------------------ search

  void _onQueryChanged(String text) {
    _debounceTimer?.cancel();
    final q = text.trim();
    if (q.length < _minQuery) {
      _searchGeneration++;
      setState(() {
        _results = null;
        _searching = false;
        _searchFailed = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounceTimer = Timer(_debounce, () => unawaited(_runSearch(q)));
  }

  Future<void> _runSearch(String query) async {
    final generation = ++_searchGeneration;
    try {
      final results = await ref.read(placeSearchProvider).search(query, near: _me);
      if (mounted && generation == _searchGeneration) {
        setState(() {
          _results = results;
          _searching = false;
          _searchFailed = false;
        });
      }
    } on Object {
      if (mounted && generation == _searchGeneration) {
        setState(() {
          _results = null;
          _searching = false;
          _searchFailed = true;
        });
      }
    }
  }

  void _choose(PlaceResult place) {
    _searchGeneration++;
    _debounceTimer?.cancel();
    _searchFocus.unfocus();
    setState(() {
      _results = null;
      _searching = false;
      _searchFailed = false;
      _search.text = place.name;
      _name.text = place.name;
    });
    _moveTo(LatLng(place.point.lat, place.point.lng), 15);
  }

  void _clearSearch() {
    _search.clear();
    _onQueryChanged('');
  }

  void _use() {
    Navigator.of(context).pop(
      Destination(
        name: _name.text.trim().isEmpty ? null : _name.text.trim(),
        lat: double.parse(_target.latitude.toStringAsFixed(6)),
        lng: double.parse(_target.longitude.toStringAsFixed(6)),
      ),
    );
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final hasInitial = widget.initial?.hasPosition ?? false;
    final me = _me;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.pickerTitle)),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _target,
                    initialZoom: hasInitial ? 13 : 4.5,
                    minZoom: 3,
                    maxZoom: 19,
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                    onMapReady: () {
                      _mapReady = true;
                      final pending = _pendingMove;
                      if (pending != null) {
                        _pendingMove = null;
                        _moveTo(pending, _pendingZoom);
                      }
                    },
                    onPositionChanged: (camera, hasGesture) {
                      _target = camera.center;
                      if (hasGesture && _searchFocus.hasFocus) {
                        _searchFocus.unfocus();
                      }
                    },
                  ),
                  children: [
                    if (ref.watch(mapTilesEnabledProvider)) osmTileLayer(dark: theme.brightness == Brightness.dark),
                    if (me != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            key: const ValueKey('me'),
                            point: LatLng(me.lat, me.lng),
                            width: 26,
                            height: 26,
                            child: Semantics(label: l10n.pickerYouAreHere, child: const _MyLocationDot()),
                          ),
                        ],
                      ),
                  ],
                ),
                const Positioned(left: AppSizes.gapS, bottom: AppSizes.gapS, child: OsmAttribution()),
                // Pin tip sits exactly on the map centre.
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 48),
                    child: Icon(Icons.location_pin, size: 56, color: theme.colorScheme.error),
                  ),
                ),
                // my location
                Positioned(
                  right: AppSizes.gapM,
                  bottom: AppSizes.gapM,
                  child: FloatingActionButton(
                    key: const Key('pickerMyLocation'),
                    heroTag: null,
                    tooltip: l10n.pickerMyLocation,
                    backgroundColor: theme.colorScheme.surface,
                    foregroundColor: theme.colorScheme.primary,
                    onPressed: _locating ? null : () => unawaited(_locateMe(ask: true, center: true)),
                    child: _locating
                        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                        : const Icon(Icons.my_location),
                  ),
                ),
                // search box + suggestions
                Positioned(
                  top: AppSizes.gapS,
                  left: AppSizes.gapS,
                  right: AppSizes.gapS,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Material(
                        elevation: 4,
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(AppSizes.radius),
                        child: TextField(
                          key: const Key('pickerSearch'),
                          controller: _search,
                          focusNode: _searchFocus,
                          textInputAction: TextInputAction.search,
                          textCapitalization: TextCapitalization.words,
                          onChanged: _onQueryChanged,
                          onSubmitted: (q) {
                            _debounceTimer?.cancel();
                            if (q.trim().length >= _minQuery) {
                              setState(() => _searching = true);
                              unawaited(_runSearch(q.trim()));
                            }
                          },
                          decoration: InputDecoration(
                            hintText: l10n.pickerSearchHint,
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: l10n.pickerClearSearch,
                                    icon: const Icon(Icons.close),
                                    onPressed: _clearSearch,
                                  ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      if (_searching || _searchFailed || _results != null) ...[
                        const SizedBox(height: 4),
                        _Suggestions(
                          searching: _searching,
                          failed: _searchFailed,
                          results: _results ?? const [],
                          onChoose: _choose,
                        ),
                      ] else if (!_searchFocus.hasFocus) ...[
                        const SizedBox(height: 4),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSizes.gapS),
                            child: Text(l10n.pickerHint, style: theme.textTheme.bodyMedium),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.gapM),
              child: Column(
                children: [
                  TextField(
                    key: const Key('pickerName'),
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: l10n.pickerName,
                      hintText: l10n.pickerNameHint,
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapS),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('pickerUse'),
                      onPressed: _use,
                      icon: const Icon(Icons.check),
                      label: Text(l10n.pickerUse),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.searching, required this.failed, required this.results, required this.onChoose});

  final bool searching;
  final bool failed;
  final List<PlaceResult> results;
  final ValueChanged<PlaceResult> onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget body;
    if (searching && results.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.all(AppSizes.gapM),
        child: Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))),
      );
    } else if (failed) {
      body = ListTile(leading: const Icon(Icons.wifi_off), title: Text(l10n.pickerSearchFailed));
    } else if (results.isEmpty) {
      body = ListTile(leading: const Icon(Icons.search_off), title: Text(l10n.pickerNoResults));
    } else {
      body = ListView(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          for (final r in results)
            ListTile(
              leading: const Icon(Icons.place),
              title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: r.detail == null ? null : Text(r.detail!, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => onChoose(r),
            ),
        ],
      );
    }
    return Material(
      elevation: 4,
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppSizes.radius),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 300), child: body),
    );
  }
}

/// Blue dot with a white ring, like other map apps.
class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF1A73E8),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 4)],
    ),
  );
}
