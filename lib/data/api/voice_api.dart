import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_envelope.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/network_providers.dart';
import '../../core/utils/json.dart';

/// `POST /trips/{id}/voice/token`.
class VoiceToken {
  const VoiceToken({
    required this.livekitUrl,
    required this.token,
    required this.roomName,
    required this.identity,
    required this.expiresAt,
  });

  final String livekitUrl;
  final String token;
  final String roomName;
  final String identity;
  final DateTime expiresAt;

  factory VoiceToken.fromJson(Map<String, Object?> json) => VoiceToken(
        livekitUrl: Json.string(json, 'livekitUrl'),
        token: Json.string(json, 'token'),
        roomName: Json.string(json, 'roomName'),
        identity: Json.string(json, 'identity'),
        expiresAt: Json.iso(json, 'expiresAt'),
      );

  @override
  String toString() => 'VoiceToken(room: $roomName, identity: $identity, expiresAt: $expiresAt, token: <redacted>)';
}

/// `GET /trips/{id}/voice/status` (only the parts the app uses).
class VoiceStatus {
  const VoiceStatus({required this.enabled, required this.exclusiveTalk, this.floorHolder});

  final bool enabled;

  /// Floor control is on: request the floor before unmuting.
  final bool exclusiveTalk;
  final String? floorHolder;

  factory VoiceStatus.fromJson(Map<String, Object?> json) => VoiceStatus(
        enabled: Json.boolOr(json, 'enabled'),
        exclusiveTalk: Json.boolOr(json, 'exclusiveTalk'),
        floorHolder: Json.stringOrNull(json, 'floorHolder'),
      );
}

/// `/api/v1/trips/{tripId}/voice/*`. Errors: 503 VOICE_UNAVAILABLE / VOICE_DISABLED, 429 VOICE_RATE_LIMITED,
/// 409 FLOOR_TAKEN (details.holder, details.expiresInMs) / NOT_FLOOR_HOLDER / FLOOR_CONTROL_DISABLED.
class VoiceApi {
  VoiceApi(this._dio);

  final Dio _dio;

  Future<VoiceToken> token(String tripId) async =>
      VoiceToken.fromJson(await _object(() => _dio.post<Object?>('/trips/$tripId/voice/token')));

  Future<VoiceStatus> status(String tripId) async =>
      VoiceStatus.fromJson(await _object(() => _dio.get<Object?>('/trips/$tripId/voice/status')));

  /// Returns when the floor is held until (renew before then).
  Future<DateTime> requestFloor(String tripId) async =>
      Json.iso(await _object(() => _dio.post<Object?>('/trips/$tripId/voice/floor/request')), 'expiresAt');

  Future<DateTime> renewFloor(String tripId) async =>
      Json.iso(await _object(() => _dio.post<Object?>('/trips/$tripId/voice/floor/renew')), 'expiresAt');

  Future<void> releaseFloor(String tripId) async {
    final res = await _call(() => _dio.post<Object?>('/trips/$tripId/voice/floor/release'));
    ApiEnvelope.unwrap(res.data, statusCode: res.statusCode);
  }

  /// Owner only.
  Future<void> setMuted(String tripId, String userId, {required bool muted}) async {
    final res = await _call(() => _dio.post<Object?>('/trips/$tripId/voice/${muted ? 'mute' : 'unmute'}/$userId'));
    ApiEnvelope.unwrap(res.data, statusCode: res.statusCode);
  }

  Future<Map<String, Object?>> _object(Future<Response<Object?>> Function() request) async {
    final res = await _call(request);
    return ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode);
  }

  Future<Response<Object?>> _call(Future<Response<Object?>> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final voiceApiProvider = Provider<VoiceApi>((ref) => VoiceApi(ref.watch(dioProvider)));
