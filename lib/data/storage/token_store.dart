import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/auth_tokens.dart';
import '../../domain/entities/user.dart';

/// Persists the session. Tokens never leave secure storage except in request headers.
abstract interface class TokenStore {
  Future<AuthTokens?> readTokens();

  Future<void> saveTokens(AuthTokens tokens);

  /// Cached profile so the app can start offline.
  Future<User?> readUser();

  Future<void> saveUser(User user);

  Future<void> clear();
}

/// Android Keystore-backed storage (flutter_secure_storage).
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _access = 'auth.accessToken';
  static const _refresh = 'auth.refreshToken';
  static const _user = 'auth.user';

  @override
  Future<AuthTokens?> readTokens() async {
    final access = await _storage.read(key: _access);
    final refresh = await _storage.read(key: _refresh);
    if (access == null || refresh == null) {
      return null;
    }
    return AuthTokens(accessToken: access, refreshToken: refresh);
  }

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    await _storage.write(key: _access, value: tokens.accessToken);
    await _storage.write(key: _refresh, value: tokens.refreshToken);
  }

  @override
  Future<User?> readUser() async {
    final raw = await _storage.read(key: _user);
    if (raw == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? User.fromJson(decoded.map((k, v) => MapEntry(k.toString(), v))) : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> saveUser(User user) => _storage.write(key: _user, value: jsonEncode(user.toJson()));

  @override
  Future<void> clear() async {
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
    await _storage.delete(key: _user);
  }
}

/// For tests and mock mode.
class InMemoryTokenStore implements TokenStore {
  InMemoryTokenStore({this._tokens, this._user});

  AuthTokens? _tokens;
  User? _user;

  @override
  Future<AuthTokens?> readTokens() async => _tokens;

  @override
  Future<void> saveTokens(AuthTokens tokens) async => _tokens = tokens;

  @override
  Future<User?> readUser() async => _user;

  @override
  Future<void> saveUser(User user) async => _user = user;

  @override
  Future<void> clear() async {
    _tokens = null;
    _user = null;
  }
}
