import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/storage/token_store.dart';
import '../config/app_config.dart';
import 'auth_interceptor.dart';
import 'logging_interceptor.dart';
import 'token_refresher.dart';

/// Secure token storage. Overridden with [InMemoryTokenStore] in tests and mock mode.
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// Broadcasts "the session ended" (refresh token rejected) so the auth controller can log out.
final sessionEndedProvider = Provider<StreamController<SessionEndReason>>((ref) {
  final controller = StreamController<SessionEndReason>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

/// Optional test hook: a fake HTTP adapter shared by both Dio instances.
final httpAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

BaseOptions _baseOptions(AppConfig config) => BaseOptions(
  baseUrl: '${config.apiBaseUrl}/api/v1',
  connectTimeout: const Duration(seconds: 10),
  sendTimeout: const Duration(seconds: 15),
  receiveTimeout: const Duration(seconds: 15),
  contentType: Headers.jsonContentType,
  responseType: ResponseType.json,
);

final tokenRefresherProvider = Provider<TokenRefresher>((ref) {
  final refreshDio = Dio(_baseOptions(ref.watch(appConfigProvider)));
  final adapter = ref.watch(httpAdapterProvider);
  if (adapter != null) {
    refreshDio.httpClientAdapter = adapter;
  }
  refreshDio.interceptors.add(LoggingInterceptor());
  return TokenRefresher(
    refreshDio: refreshDio,
    store: ref.watch(tokenStoreProvider),
    onSessionEnded: (reason) => ref.read(sessionEndedProvider).add(reason),
  );
});

/// The app's API client: base URL `<API_BASE_URL>/api/v1`, bearer auth with refresh-and-retry, safe logging.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(_baseOptions(ref.watch(appConfigProvider)));
  final adapter = ref.watch(httpAdapterProvider);
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }
  dio.interceptors.addAll([
    AuthInterceptor(dio: dio, store: ref.watch(tokenStoreProvider), refresher: ref.watch(tokenRefresherProvider)),
    LoggingInterceptor(),
  ]);
  ref.onDispose(dio.close);
  return dio;
});
