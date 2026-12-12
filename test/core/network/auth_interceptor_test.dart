import 'dart:async';

import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/network/api_exception.dart';
import 'package:convoyapp/core/network/network_providers.dart';
import 'package:convoyapp/core/network/token_refresher.dart';
import 'package:convoyapp/data/api/auth_api.dart';
import 'package:convoyapp/data/storage/token_store.dart';
import 'package:convoyapp/domain/entities/auth_tokens.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http.dart';

void main() {
  late FakeHttpAdapter http;
  late InMemoryTokenStore store;
  late ProviderContainer container;
  late List<SessionEndReason> ended;
  late String oldAccess;
  late String newAccess;

  setUp(() {
    http = FakeHttpAdapter();
    oldAccess = fakeJwt(sub: 'old');
    newAccess = fakeJwt(sub: 'new');
    store = InMemoryTokenStore(tokens: AuthTokens(accessToken: oldAccess, refreshToken: 'r-1'));
    container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(AppConfig.from(api: 'https://api.test')),
      tokenStoreProvider.overrideWithValue(store),
      httpAdapterProvider.overrideWithValue(http),
    ]);
    ended = [];
    final sub = container.read(sessionEndedProvider).stream.listen(ended.add);
    addTearDown(sub.cancel);
    addTearDown(container.dispose);

    // protected endpoint: accepts only the new token
    http.on('GET', '/users/me', (r) async => r.headers['Authorization'] == 'Bearer $newAccess'
        ? FakeResponse.ok(userJson())
        : FakeResponse.error(401, 'UNAUTHORIZED'));
  });

  Dio dio() => container.read(dioProvider);

  test('uses the base URL and attaches the bearer token', () async {
    http.on('GET', '/ping', (r) async => FakeResponse.ok('pong'));
    await dio().get<Object?>('/ping');
    final req = http.requests.single;
    expect(req.uri.toString(), 'https://api.test/api/v1/ping');
    expect(req.headers['Authorization'], 'Bearer $oldAccess');
  });

  test('401 -> refresh once -> retry once with the new token', () async {
    http.on('POST', '/auth/refresh', (r) async {
      expect((r.data as Map)['refreshToken'], 'r-1');
      return FakeResponse.ok({'accessToken': newAccess, 'refreshToken': 'r-2', 'tokenType': 'Bearer', 'expiresIn': 900});
    });

    final res = await dio().get<Object?>('/users/me');

    expect(res.statusCode, 200);
    expect(http.count('POST', '/auth/refresh'), 1);
    expect(http.count('GET', '/users/me'), 2);
    final saved = await store.readTokens();
    expect(saved!.accessToken, newAccess);
    expect(saved.refreshToken, 'r-2'); // rotated token persisted
  });

  test('concurrent 401s share a single refresh (rotated refresh token is single-use)', () async {
    final gate = Completer<void>();
    http.on('POST', '/auth/refresh', (r) async {
      await gate.future;
      return FakeResponse.ok({'accessToken': newAccess, 'refreshToken': 'r-2'});
    });

    final calls = [dio().get<Object?>('/users/me'), dio().get<Object?>('/users/me'), dio().get<Object?>('/users/me')];
    await Future<void>.delayed(const Duration(milliseconds: 50));
    gate.complete();
    final results = await Future.wait(calls);

    expect(results.map((r) => r.statusCode), everyElement(200));
    expect(http.count('POST', '/auth/refresh'), 1);
  });

  test('rejected refresh token ends the session and clears storage', () async {
    http.on('POST', '/auth/refresh', (r) async => FakeResponse.error(401, 'INVALID_REFRESH_TOKEN'));

    await expectLater(
      dio().get<Object?>('/users/me'),
      throwsA(isA<DioException>().having((e) => ApiException.fromDio(e).kind, 'kind', ApiErrorKind.unauthorized)),
    );
    await Future<void>.delayed(Duration.zero);
    expect(await store.readTokens(), isNull);
    expect(ended, [SessionEndReason.expired]);
  });

  test('retry happens only once: a second 401 is returned to the caller', () async {
    http.on('POST', '/auth/refresh', (r) async => FakeResponse.ok({'accessToken': fakeJwt(sub: 'still-bad'), 'refreshToken': 'r-2'}));

    await expectLater(dio().get<Object?>('/users/me'), throwsA(isA<DioException>()));
    expect(http.count('POST', '/auth/refresh'), 1);
    expect(http.count('GET', '/users/me'), 2);
  });

  test('auth endpoints never trigger a refresh: wrong OTP stays a 401 INVALID_OTP', () async {
    http.on('POST', '/auth/otp/verify', (r) async => FakeResponse.error(401, 'INVALID_OTP', details: {'remainingAttempts': 4}));

    final api = container.read(authApiProvider);
    await expectLater(
      api.verifyOtp('+919876543210', '000000'),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'INVALID_OTP')
          .having((e) => e.remainingAttempts, 'remainingAttempts', 4)),
    );
    expect(http.count('POST', '/auth/refresh'), 0);
    expect(http.requests.single.headers.containsKey('Authorization'), isFalse);
  });

  test('access token about to expire is refreshed before the request is sent', () async {
    await store.saveTokens(AuthTokens(accessToken: fakeJwt(expiresIn: const Duration(seconds: 10)), refreshToken: 'r-1'));
    http.on('POST', '/auth/refresh', (r) async => FakeResponse.ok({'accessToken': newAccess, 'refreshToken': 'r-2'}));

    await dio().get<Object?>('/users/me');

    expect(http.count('POST', '/auth/refresh'), 1);
    expect(http.count('GET', '/users/me'), 1); // no 401 round trip needed
  });

  test('network failures map to ApiErrorKind.network', () {
    final e = ApiException.fromDio(DioException.connectionError(
      requestOptions: RequestOptions(path: '/x'),
      reason: 'refused',
    ));
    expect(e.kind, ApiErrorKind.network);
    expect(e.isNetworkProblem, isTrue);
  });
}
