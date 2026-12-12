import 'dart:convert';

/// Reads claims from a JWT WITHOUT verifying it (the server verifies). Used only to know when to refresh.
abstract final class Jwt {
  /// The `exp` claim, or null if the token is not a readable JWT.
  static DateTime? expiry(String token) {
    final parts = token.split('.');
    if (parts.length != 3) {
      return null;
    }
    try {
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final claims = jsonDecode(payload);
      if (claims is Map && claims['exp'] is num) {
        return DateTime.fromMillisecondsSinceEpoch((claims['exp'] as num).toInt() * 1000, isUtc: true);
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
