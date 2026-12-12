import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A canned HTTP response.
class FakeResponse {
  const FakeResponse(this.status, this.body);

  final int status;
  final Object? body;

  static FakeResponse ok(Object? data) => FakeResponse(200, {'success': true, 'data': data, 'error': null});

  static FakeResponse error(int status, String code, {Object? details}) => FakeResponse(status, {
        'success': false,
        'data': null,
        'error': {'code': code, 'message': code, 'details': details},
      });
}

typedef FakeHandler = Future<FakeResponse> Function(RequestOptions request);

/// Routes requests by "METHOD /path" to handlers and records every request (including retries).
class FakeHttpAdapter implements HttpClientAdapter {
  final Map<String, FakeHandler> handlers = {};
  final List<RequestOptions> requests = [];

  void on(String method, String path, FakeHandler handler) => handlers['$method $path'] = handler;

  int count(String method, String path) => requests.where((r) => r.method == method && r.path == path).length;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final handler = handlers['${options.method} ${options.path}'];
    if (handler == null) {
      return ResponseBody.fromString('{"success":false}', 404, headers: _json);
    }
    final res = await handler(options);
    return ResponseBody.fromString(jsonEncode(res.body), res.status, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

/// Builds an unsigned JWT whose `exp` is [expiresIn] from now (the app never verifies signatures).
String fakeJwt({Duration expiresIn = const Duration(minutes: 15), String sub = 'user-1'}) {
  String part(Map<String, Object> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(expiresIn).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256'})}.${part({'sub': sub, 'exp': exp})}.c2ln';
}

Map<String, Object?> userJson({String id = 'u-1', String? name = 'Aarav', String? vehicleType = 'BIKE'}) => {
      'id': id,
      'phone': '+919876543210',
      'name': name,
      'vehicleType': vehicleType,
      'vehicleLabel': null,
      'avatarColor': '#1E88E5',
      'createdAt': '2026-12-01T10:00:00Z',
      'updatedAt': '2026-12-01T10:00:00Z',
    };
