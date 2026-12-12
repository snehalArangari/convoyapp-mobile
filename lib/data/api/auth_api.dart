import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_envelope.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/auth_interceptor.dart';
import '../../core/network/network_providers.dart';
import '../../domain/entities/auth_tokens.dart';
import '../../domain/entities/user.dart';

/// Result of `POST /auth/otp/verify`.
class AuthResult {
  const AuthResult({required this.tokens, required this.user, required this.isNewUser});

  final AuthTokens tokens;
  final User user;
  final bool isNewUser;
}

/// `/api/v1/auth/*`. All calls skip bearer auth and token refresh: a 401 here means wrong OTP / bad refresh token.
class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  static final _noAuth = Options(extra: {RequestFlags.skipAuth: true});

  /// Sends an OTP. Returns how long it is valid.
  Future<Duration> requestOtp(String phone) async {
    final data = await _post('/auth/otp/request', {'phone': phone});
    return Duration(seconds: (data['expiresInSeconds'] as num?)?.toInt() ?? 300);
  }

  Future<AuthResult> verifyOtp(String phone, String otp) async {
    final data = await _post('/auth/otp/verify', {'phone': phone, 'otp': otp});
    return AuthResult(
      tokens: AuthTokens(
        accessToken: data['accessToken']! as String,
        refreshToken: data['refreshToken']! as String,
      ),
      user: User.fromJson((data['user']! as Map).map((k, v) => MapEntry(k.toString(), v))),
      isNewUser: data['isNewUser'] == true,
    );
  }

  /// Revokes the refresh token (idempotent on the server).
  Future<void> logout(String refreshToken) async {
    try {
      await _dio.post<Object?>('/auth/logout', data: {'refreshToken': refreshToken}, options: _noAuth);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> _post(String path, Map<String, Object?> body) async {
    try {
      final res = await _dio.post<Object?>(path, data: body, options: _noAuth);
      return ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(ref.watch(dioProvider)));
