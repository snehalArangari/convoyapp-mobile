import '../../core/utils/jwt.dart';

/// Access (15 min JWT) + refresh (7 days, opaque, rotated on use) token pair.
class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;

  /// Expiry of the access token, read from its `exp` claim.
  DateTime? get accessExpiresAt => Jwt.expiry(accessToken);

  /// True if the access token is expired or expires within [margin].
  bool accessExpiresWithin(Duration margin, {DateTime? now}) {
    final exp = accessExpiresAt;
    if (exp == null) {
      return true;
    }
    return !exp.isAfter((now ?? DateTime.now().toUtc()).add(margin));
  }

  @override
  String toString() => 'AuthTokens(access: <redacted>, refresh: <redacted>, exp: $accessExpiresAt)';
}
