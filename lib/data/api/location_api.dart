import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_envelope.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/network_providers.dart';
import '../../domain/entities/live.dart';
import '../ws/live_protocol.dart';

/// REST fallback for live location (used while the WebSocket is down).
class LocationApi {
  LocationApi(this._dio);

  final Dio _dio;

  /// Returns the server's verdict: ACCEPTED, LOW_ACCURACY or RATE_LIMITED.
  Future<String> post(String tripId, LocationFix fix) async {
    try {
      final res = await _dio.post<Object?>('/trips/$tripId/location', data: fix.toJson());
      final data = ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode);
      return (data['status'] as String?) ?? 'ACCEPTED';
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Latest position and presence of every current member (same shape as SNAPSHOT members).
  Future<List<LiveMember>> locations(String tripId) async {
    try {
      final res = await _dio.get<Object?>('/trips/$tripId/locations');
      return ApiEnvelope.unwrapList(res.data, statusCode: res.statusCode).map(LiveProtocol.memberFromJson).toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final locationApiProvider = Provider<LocationApi>((ref) => LocationApi(ref.watch(dioProvider)));
