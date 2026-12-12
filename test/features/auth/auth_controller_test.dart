import 'package:convoyapp/core/config/app_config.dart';
import 'package:convoyapp/core/network/network_providers.dart';
import 'package:convoyapp/core/network/token_refresher.dart';
import 'package:convoyapp/data/storage/token_store.dart';
import 'package:convoyapp/domain/entities/auth_tokens.dart';
import 'package:convoyapp/domain/entities/user.dart';
import 'package:convoyapp/features/auth/auth_controller.dart';
import 'package:convoyapp/router.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_http.dart';

void main() {
  late FakeHttpAdapter http;

  ProviderContainer containerWith(InMemoryTokenStore store) {
    final c = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(AppConfig.from(api: 'https://api.test')),
      tokenStoreProvider.overrideWithValue(store),
      httpAdapterProvider.overrideWithValue(http),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => http = FakeHttpAdapter());

  group('bootstrap', () {
    test('no stored tokens -> logged out', () async {
      final c = containerWith(InMemoryTokenStore());
      await c.read(authControllerProvider.notifier).bootstrap();
      expect(c.read(authControllerProvider).status, AuthStatus.unauthenticated);
    });

    test('valid tokens -> profile refreshed from the server', () async {
      http.on('GET', '/users/me', (r) async => FakeResponse.ok(userJson(name: 'Server name')));
      final c = containerWith(InMemoryTokenStore(tokens: AuthTokens(accessToken: fakeJwt(), refreshToken: 'r')));
      await c.read(authControllerProvider.notifier).bootstrap();
      final state = c.read(authControllerProvider);
      expect(state.status, AuthStatus.authenticated);
      expect(state.user!.name, 'Server name');
    });

    test('expired access token is refreshed first', () async {
      http.on('POST', '/auth/refresh', (r) async => FakeResponse.ok({'accessToken': fakeJwt(), 'refreshToken': 'r2'}));
      http.on('GET', '/users/me', (r) async => FakeResponse.ok(userJson()));
      final store = InMemoryTokenStore(
          tokens: AuthTokens(accessToken: fakeJwt(expiresIn: const Duration(minutes: -1)), refreshToken: 'r'));
      final c = containerWith(store);
      await c.read(authControllerProvider.notifier).bootstrap();
      expect(http.count('POST', '/auth/refresh'), 1);
      expect((await store.readTokens())!.refreshToken, 'r2');
      expect(c.read(authControllerProvider).status, AuthStatus.authenticated);
    });

    test('rejected refresh token -> logged out with "expired" reason', () async {
      http.on('POST', '/auth/refresh', (r) async => FakeResponse.error(401, 'INVALID_REFRESH_TOKEN'));
      final store = InMemoryTokenStore(
          tokens: AuthTokens(accessToken: fakeJwt(expiresIn: const Duration(minutes: -1)), refreshToken: 'r'));
      final c = containerWith(store);
      await c.read(authControllerProvider.notifier).bootstrap();
      final state = c.read(authControllerProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.endReason, SessionEndReason.expired);
      expect(await store.readTokens(), isNull);
    });

    test('offline with a cached profile -> start the app anyway', () async {
      http.on('GET', '/users/me', (r) async => throw DioException.connectionError(requestOptions: r, reason: 'offline'));
      final cached = User.fromJson(userJson(name: 'Cached'));
      final c = containerWith(
          InMemoryTokenStore(tokens: AuthTokens(accessToken: fakeJwt(), refreshToken: 'r'), user: cached));
      await c.read(authControllerProvider.notifier).bootstrap();
      expect(c.read(authControllerProvider).user!.name, 'Cached');
    });
  });

  test('verifyOtp stores the session; a new user must set up a profile', () async {
    http.on('POST', '/auth/otp/verify', (r) async => FakeResponse.ok({
          'accessToken': fakeJwt(),
          'refreshToken': 'r1',
          'user': userJson(name: null, vehicleType: null),
          'isNewUser': true,
        }));
    final store = InMemoryTokenStore();
    final c = containerWith(store);

    await c.read(authControllerProvider.notifier).verifyOtp('+919876543210', '123456');

    final state = c.read(authControllerProvider);
    expect(state.status, AuthStatus.authenticated);
    expect(state.needsProfile, isTrue);
    expect((await store.readTokens())!.refreshToken, 'r1');
    expect(authRedirect(state, AppRoutes.home), AppRoutes.profileSetup);
  });

  test('logout revokes the refresh token and clears storage even if the call fails', () async {
    http.on('POST', '/auth/logout', (r) async => throw DioException.connectionError(requestOptions: r, reason: 'x'));
    final store = InMemoryTokenStore(tokens: AuthTokens(accessToken: fakeJwt(), refreshToken: 'r'));
    final c = containerWith(store);

    await c.read(authControllerProvider.notifier).logout();

    expect(http.count('POST', '/auth/logout'), 1);
    expect(await store.readTokens(), isNull);
    expect(c.read(authControllerProvider).status, AuthStatus.unauthenticated);
  });
}
