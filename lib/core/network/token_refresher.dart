import 'dart:async';

import 'package:dio/dio.dart';

import '../../data/storage/token_store.dart';
import '../../domain/entities/auth_tokens.dart';
import '../logging/app_logger.dart';
import 'api_envelope.dart';
import 'api_exception.dart';

/// Why the session ended (shown on the login screen).
enum SessionEndReason { expired, loggedOut }

/// Refreshes the access token with `POST /auth/refresh`. Single-flight: concurrent callers (several requests that
/// got 401 at once, the WebSocket reconnecting) share one refresh call, because the refresh token is rotated and can
/// only be used once.
class TokenRefresher {
  TokenRefresher({required Dio refreshDio, required this._store, required this.onSessionEnded}) : _dio = refreshDio;

  /// A Dio WITHOUT the auth interceptor (otherwise a 401 here would recurse).
  final Dio _dio;
  final TokenStore _store;

  /// Called when the refresh token is rejected: the user must log in again.
  final void Function(SessionEndReason reason) onSessionEnded;

  Future<AuthTokens>? _inFlight;

  /// Returns tokens whose access token is valid for at least [minValidity]; refreshes if needed.
  Future<AuthTokens> ensureFresh({Duration minValidity = const Duration(seconds: 60)}) async {
    final current = await _store.readTokens();
    if (current == null) {
      throw const ApiException(kind: ApiErrorKind.unauthorized, code: 'NO_SESSION');
    }
    if (!current.accessExpiresWithin(minValidity)) {
      return current;
    }
    return refresh();
  }

  /// Forces a refresh (single-flight).
  Future<AuthTokens> refresh() => _inFlight ??= _doRefresh().whenComplete(() => _inFlight = null);

  Future<AuthTokens> _doRefresh() async {
    final current = await _store.readTokens();
    if (current == null) {
      throw const ApiException(kind: ApiErrorKind.unauthorized, code: 'NO_SESSION');
    }
    try {
      final res = await _dio.post<Object?>('/auth/refresh', data: {'refreshToken': current.refreshToken});
      final data = ApiEnvelope.unwrapObject(res.data, statusCode: res.statusCode);
      final tokens = AuthTokens(
        accessToken: data['accessToken']! as String,
        refreshToken: data['refreshToken']! as String,
      );
      await _store.saveTokens(tokens);
      AppLogger.d('auth', 'Access token refreshed (exp ${tokens.accessExpiresAt})');
      return tokens;
    } on DioException catch (e) {
      final error = ApiException.fromDio(e);
      if (error.kind == ApiErrorKind.unauthorized) {
        AppLogger.i('auth', 'Refresh token rejected: session expired');
        await _store.clear();
        onSessionEnded(SessionEndReason.expired);
      }
      throw error;
    }
  }
}
