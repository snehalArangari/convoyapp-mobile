import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_envelope.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/network_providers.dart';
import '../../domain/entities/trip.dart';

/// `/api/v1/trips/*`. Membership and ownership are enforced by the server; errors surface as [ApiException]
/// (e.g. 409 TRIP_FULL, ALREADY_IN_ACTIVE_TRIP, TRIP_ENDED; 403 NOT_TRIP_OWNER).
class TripApi {
  TripApi(this._dio);

  final Dio _dio;

  Future<Trip> create({required String name, Destination destination = const Destination()}) =>
      _trip(() => _dio.post<Object?>('/trips', data: {'name': name.trim(), ...destination.toJson()}));

  Future<Trip> join(String code) => _trip(() => _dio.post<Object?>('/trips/join', data: {'code': code}));

  Future<Trip> get(String tripId) => _trip(() => _dio.get<Object?>('/trips/$tripId'));

  /// The user's active trip, or null. (The API returns a list; the one-active-trip rule makes it 0 or 1 items.)
  Future<Trip?> active() async {
    final res = await _call(() => _dio.get<Object?>('/trips/active'));
    final list = ApiEnvelope.unwrapList(res.data, statusCode: res.statusCode);
    return list.isEmpty ? null : Trip.fromJson(list.first);
  }

  /// Ended trips, newest first.
  Future<PageResult<TripSummary>> history({int page = 0, int size = 20}) async {
    final res = await _call(() => _dio.get<Object?>('/trips/history', queryParameters: {'page': page, 'size': size}));
    return PageResult.fromJson(ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode), TripSummary.fromJson);
  }

  Future<void> leave(String tripId) async {
    final res = await _call(() => _dio.post<Object?>('/trips/$tripId/leave'));
    ApiEnvelope.unwrap(res.data, statusCode: res.statusCode);
  }

  Future<Trip> end(String tripId) => _trip(() => _dio.post<Object?>('/trips/$tripId/end'));

  Future<Trip> removeMember(String tripId, String userId) =>
      _trip(() => _dio.delete<Object?>('/trips/$tripId/members/$userId'));

  /// Owner only. The backend requires name, lat and lng.
  Future<Trip> updateDestination(String tripId, Destination destination) =>
      _trip(() => _dio.put<Object?>('/trips/$tripId/destination', data: {
            'destinationName': destination.name?.trim(),
            'destinationLat': destination.lat,
            'destinationLng': destination.lng,
          }));

  Future<Trip> _trip(Future<Response<Object?>> Function() request) async {
    final res = await _call(request);
    return Trip.fromJson(ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode));
  }

  Future<Response<Object?>> _call(Future<Response<Object?>> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final tripApiProvider = Provider<TripApi>((ref) => TripApi(ref.watch(dioProvider)));
