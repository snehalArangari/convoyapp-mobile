import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/network/network_providers.dart';
import '../../core/utils/geo.dart';
import 'route_models.dart';

/// Calculates a driving route between two points.
// ignore: one_member_abstracts
abstract interface class RouteService {
  Future<TripRoute> route(GeoPoint from, GeoPoint to);
}

/// OSRM (OpenStreetMap routing), by default the free public server at router.project-osrm.org: no key, light use only.
///
/// Uses its own Dio (no auth header - the token is for our backend only) and no request logging, so positions never
/// reach the log.
class OsrmRouteService implements RouteService {
  OsrmRouteService(this._dio);

  final Dio _dio;

  static String _coord(GeoPoint p) => '${p.lng.toStringAsFixed(6)},${p.lat.toStringAsFixed(6)}';

  @override
  Future<TripRoute> route(GeoPoint from, GeoPoint to) async {
    final Response<Object?> res;
    try {
      res = await _dio.get<Object?>(
        '/route/v1/driving/${_coord(from)};${_coord(to)}',
        queryParameters: const {'overview': 'full', 'geometries': 'geojson', 'steps': 'true', 'alternatives': 'false'},
      );
    } on DioException catch (e) {
      // OSRM answers "no route" with HTTP 400 and code NoRoute
      final body = e.response?.data;
      if (body is Map<String, dynamic> && (body['code'] == 'NoRoute' || body['code'] == 'NoSegment')) {
        throw const RouteException(RouteErrorKind.noRoute);
      }
      throw const RouteException(RouteErrorKind.network);
    }
    final body = res.data;
    if (body is! Map<String, dynamic>) {
      throw const RouteException(RouteErrorKind.invalidResponse);
    }
    return TripRoute.fromOsrm(body);
  }
}

final routeServiceProvider = Provider<RouteService>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ref.watch(appConfigProvider).routingBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.json,
      headers: const {'User-Agent': 'ConvoyApp (Android; com.convoyapp.app)'},
    ),
  );
  final adapter = ref.watch(httpAdapterProvider);
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }
  ref.onDispose(dio.close);
  return OsrmRouteService(dio);
});
