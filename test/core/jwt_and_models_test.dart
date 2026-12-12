import 'package:convoyapp/core/network/api_envelope.dart';
import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/core/utils/jwt.dart';
import 'package:convoyapp/domain/entities/auth_tokens.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_http.dart';

void main() {
  test('reads the JWT exp claim', () {
    final exp = Jwt.expiry(fakeJwt(expiresIn: const Duration(minutes: 15)))!;
    expect(exp.difference(DateTime.now().toUtc()).inMinutes, inInclusiveRange(14, 15));
    expect(Jwt.expiry('not-a-jwt'), isNull);
    expect(Jwt.expiry('a.!!!.c'), isNull);
  });

  test('AuthTokens never prints secrets and knows when to refresh', () {
    final t = AuthTokens(accessToken: fakeJwt(expiresIn: const Duration(seconds: 30)), refreshToken: 'secret-r');
    expect(t.toString(), isNot(contains('secret-r')));
    expect(t.accessExpiresWithin(const Duration(minutes: 1)), isTrue);
    expect(t.accessExpiresWithin(Duration.zero), isFalse);
  });

  test('envelope unwrapping', () {
    expect(ApiEnvelope.unwrapObject({'success': true, 'data': {'a': 1}, 'error': null}), {'a': 1});
    expect(ApiEnvelope.unwrap({'success': true, 'data': null, 'error': null}), isNull);
    expect(
      () => ApiEnvelope.unwrap({'success': false, 'data': null, 'error': {'code': 'TRIP_FULL', 'message': 'full'}},
          statusCode: 409),
      throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.conflict).having((e) => e.code, 'code', 'TRIP_FULL')),
    );
    expect(() => ApiEnvelope.unwrap('<html>'), throwsA(isA<ApiException>()));
  });

  test('User parsing and profile completeness', () {
    final u = User.fromJson(userJson());
    expect(u.vehicleType, VehicleType.bike);
    expect(u.needsProfile, isFalse);
    expect(User.fromJson(userJson(name: '  ')).needsProfile, isTrue);
    expect(User.fromJson(userJson(vehicleType: 'TRUCK')).vehicleType, isNull);
    expect(User.fromJson(u.toJson()), u);
  });
}
