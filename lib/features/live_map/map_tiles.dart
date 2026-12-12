import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// OpenStreetMap tiles: free, no API key, no billing. The public tile server is meant for light use (fine for
/// testing with friends); for a public launch switch [osmTileUrl] to a hosted tile provider.
const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Base map layer. Dark theme gets inverted, dimmed tiles so the screen stays readable at night.
Widget osmTileLayer({required bool dark}) => TileLayer(
  urlTemplate: osmTileUrl,
  userAgentPackageName: 'com.convoyapp.app', // OSM tile policy: identify the app
  maxNativeZoom: 19,
  tileBuilder: dark ? darkModeTileBuilder : null,
);

/// "© OpenStreetMap contributors" - required by the OSM licence, tappable.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.85),
    borderRadius: BorderRadius.circular(6),
    child: InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () =>
          launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'), mode: LaunchMode.externalApplication),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 11, color: Colors.black87)),
      ),
    ),
  );
}

/// Off in widget tests (no network there); always on in the app.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);
