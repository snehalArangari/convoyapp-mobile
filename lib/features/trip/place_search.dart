import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/network/network_providers.dart';
import '../../core/utils/geo.dart';

/// A place found by name.
class PlaceResult {
  const PlaceResult({required this.name, required this.point, this.detail});

  /// e.g. "Lonavala".
  final String name;

  /// e.g. "Pune, Maharashtra, India".
  final String? detail;
  final GeoPoint point;
}

/// Finds places by name.
// ignore: one_member_abstracts
abstract interface class PlaceSearch {
  /// Up to 8 places matching [query], ranked closer to [near] when given.
  Future<List<PlaceResult>> search(String query, {GeoPoint? near});
}

class PlaceSearchException implements Exception {
  const PlaceSearchException();
}

/// Photon (komoot's OpenStreetMap search, made for search-as-you-type): free public server, no key, fair use.
///
/// Only the typed text and a ~1 km rounded position (for ranking) are sent. No request logging.
class PhotonPlaceSearch implements PlaceSearch {
  PhotonPlaceSearch(this._dio);

  final Dio _dio;

  @override
  Future<List<PlaceResult>> search(String query, {GeoPoint? near}) async {
    try {
      final res = await _dio.get<Object?>(
        '/api/',
        queryParameters: {
          'q': query,
          'limit': 8,
          'lang': 'en',
          if (near != null) 'lat': near.lat.toStringAsFixed(2),
          if (near != null) 'lon': near.lng.toStringAsFixed(2),
        },
      );
      final body = res.data;
      if (body is! Map<String, dynamic>) {
        throw const PlaceSearchException();
      }
      return parsePhoton(body);
    } on DioException {
      throw const PlaceSearchException();
    }
  }

  /// GeoJSON FeatureCollection -> results (features without a usable name or point are skipped).
  static List<PlaceResult> parsePhoton(Map<String, dynamic> json) {
    final features = json['features'];
    if (features is! List) {
      return const [];
    }
    final results = <PlaceResult>[];
    for (final f in features) {
      if (f is! Map<String, dynamic>) {
        continue;
      }
      final coords = (f['geometry'] as Map<String, dynamic>?)?['coordinates'];
      final p = f['properties'];
      if (coords is! List || coords.length < 2 || p is! Map<String, dynamic>) {
        continue;
      }
      String? s(String key) {
        final v = p[key];
        return v is String && v.trim().isNotEmpty ? v.trim() : null;
      }

      final street = s('street');
      final name =
          s('name') ?? (street == null ? null : [street, ?s('housenumber')].join(' ')) ?? s('city') ?? s('district');
      if (name == null) {
        continue;
      }
      // "town", "bus_station" -> "Town", "Bus station": tells apart the town and its station of the same name
      final rawKind = s('osm_value')?.replaceAll('_', ' ');
      final kind = rawKind == null || rawKind == 'yes' ? null : '${rawKind[0].toUpperCase()}${rawKind.substring(1)}';
      final area = <String>[];
      for (final part in [s('district'), s('city'), s('county'), s('state'), s('country')]) {
        if (part != null && part != name && !area.contains(part)) {
          area.add(part);
        }
      }
      final detail = [?kind, if (area.isNotEmpty) area.join(', ')].join(' · ');
      results.add(
        PlaceResult(
          name: name,
          detail: detail.isEmpty ? null : detail,
          point: GeoPoint((coords[1] as num).toDouble(), (coords[0] as num).toDouble()),
        ),
      );
    }
    return results;
  }
}

final placeSearchProvider = Provider<PlaceSearch>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ref.watch(appConfigProvider).placesBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      responseType: ResponseType.json,
      headers: const {'User-Agent': 'ConvoyApp (Android; com.convoyapp.app)'},
    ),
  );
  final adapter = ref.watch(httpAdapterProvider);
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }
  ref.onDispose(dio.close);
  return PhotonPlaceSearch(dio);
});
