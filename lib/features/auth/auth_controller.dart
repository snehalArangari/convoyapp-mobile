import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/network_providers.dart';
import '../../core/network/token_refresher.dart';
import '../../data/api/auth_api.dart';
import '../../data/api/user_api.dart';
import '../../data/storage/token_store.dart';
import '../../domain/entities/user.dart';

enum AuthStatus {
  /// Splash: stored session not checked yet.
  unknown,
  unauthenticated,
  authenticated,
}

class AuthState {
  const AuthState._(this.status, {this.user, this.endReason});

  const AuthState.unknown() : this._(AuthStatus.unknown);

  const AuthState.unauthenticated({SessionEndReason? reason})
      : this._(AuthStatus.unauthenticated, endReason: reason);

  const AuthState.authenticated(User user) : this._(AuthStatus.authenticated, user: user);

  final AuthStatus status;
  final User? user;

  /// Set when the user was logged out by the system (expired session) to explain why.
  final SessionEndReason? endReason;

  bool get needsProfile => user?.needsProfile ?? false;
}

/// Owns the session: splash bootstrap, OTP login, profile save, logout and forced logout on expiry.
class AuthController extends Notifier<AuthState> {
  late TokenStore _store;
  late AuthApi _authApi;
  late UserApi _userApi;
  late TokenRefresher _refresher;

  @override
  AuthState build() {
    _store = ref.watch(tokenStoreProvider);
    _authApi = ref.watch(authApiProvider);
    _userApi = ref.watch(userApiProvider);
    _refresher = ref.watch(tokenRefresherProvider);
    final sub = ref.watch(sessionEndedProvider).stream.listen((reason) {
      state = AuthState.unauthenticated(reason: reason);
    });
    ref.onDispose(sub.cancel);
    return const AuthState.unknown();
  }

  /// Splash: restore the stored session, refreshing the access token if needed.
  /// Offline start works: with tokens and a cached profile we go straight to the app.
  Future<void> bootstrap() async {
    final tokens = await _store.readTokens();
    if (tokens == null) {
      state = const AuthState.unauthenticated();
      return;
    }
    final cached = await _store.readUser();
    try {
      await _refresher.ensureFresh();
      final user = await _userApi.me();
      await _store.saveUser(user);
      state = AuthState.authenticated(user);
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        await _store.clear();
        state = const AuthState.unauthenticated(reason: SessionEndReason.expired);
      } else if (cached != null) {
        AppLogger.i('auth', 'Starting offline with cached profile (${e.code})');
        state = AuthState.authenticated(cached);
      } else {
        rethrow; // splash shows the error with a retry button
      }
    }
  }

  /// Step 1 of login. Throws [ApiException] (e.g. 429 OTP_RATE_LIMITED / OTP_BLOCKED).
  Future<Duration> requestOtp(String phone) => _authApi.requestOtp(phone);

  /// Step 2 of login. On success the router moves on (profile setup for new users, home otherwise).
  Future<AuthResult> verifyOtp(String phone, String otp) async {
    final result = await _authApi.verifyOtp(phone, otp);
    await _store.saveTokens(result.tokens);
    await _store.saveUser(result.user);
    state = AuthState.authenticated(result.user);
    AppLogger.i('auth', 'Logged in (newUser=${result.isNewUser})');
    return result;
  }

  Future<User> saveProfile(ProfileUpdate update) async {
    final user = await _userApi.updateProfile(update);
    await _store.saveUser(user);
    state = AuthState.authenticated(user);
    return user;
  }

  /// Revokes the refresh token (best effort) and clears local state.
  Future<void> logout() async {
    final tokens = await _store.readTokens();
    if (tokens != null) {
      try {
        await _authApi.logout(tokens.refreshToken);
      } on ApiException catch (e) {
        AppLogger.i('auth', 'Logout call failed (${e.code}); clearing local session anyway');
      }
    }
    await _store.clear();
    state = const AuthState.unauthenticated(reason: SessionEndReason.loggedOut);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
