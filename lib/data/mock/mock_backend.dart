import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/logging/app_logger.dart';
import '../ws/live_connection.dart';
import 'mock_convoy.dart';

/// In-memory fake of the ConvoyApp backend for `--dart-define=MOCK_MODE=true`.
///
/// * Any phone number; the OTP is always **123456**.
/// * You start in an active trip "Mock convoy" with four simulated riders (see [MockConvoy]).
/// * REST and the live WebSocket are served through the app's real Dio client and socket manager.
class MockBackend {
  MockBackend({this.latency = const Duration(milliseconds: 250)});

  static const otp = '123456';
  static const meId = 'mock-me';
  static const tripId = 'mock-trip';

  final Duration latency;
  Map<String, Object?>? _user;
  String _phone = '+919876543210';
  Map<String, Object?>? _trip;
  final List<Map<String, Object?>> _history = [
    _summary('mock-h1', 'Goa coastal run', 'Goa', DateTime.utc(2026, 11, 22, 6), const Duration(hours: 9)),
    _summary('mock-h2', 'Sunrise at Sinhagad', 'Sinhagad Fort', DateTime.utc(2026, 11, 8, 0, 30), const Duration(hours: 4)),
    _summary('mock-h3', 'Nashik vineyards', 'Nashik', DateTime.utc(2026, 10, 25, 3), const Duration(hours: 7)),
  ];
  MockConvoy? _convoy;
  final List<MockLiveConnection> _connections = [];
  int _tokenSerial = 0;

  MockConvoy get convoy => _convoy ??= MockConvoy(meId: meId, meName: (_user?['name'] as String?) ?? 'You');

  // ------------------------------------------------------------------ live

  /// The LiveConnector used in mock mode.
  Future<LiveConnection> connect(Uri uri) async {
    await Future<void>.delayed(latency);
    final segments = uri.pathSegments; // ws, v1, trips, {id}, live
    final requested = segments.length >= 4 ? segments[3] : '';
    if (_trip == null || _trip!['id'] != requested) {
      throw const LiveHandshakeException(403);
    }
    final conn = MockLiveConnection(this, convoy);
    _connections.add(conn);
    return conn;
  }

  void _closeAll(int code, String reason, {String? frame}) {
    for (final c in List.of(_connections)) {
      if (frame != null) {
        c.push(frame);
      }
      c.serverClose(code, reason);
    }
    _connections.clear();
  }

  // ------------------------------------------------------------------ REST

  Future<({int status, Object? body})> handle(String method, String path, Object? body) async {
    await Future<void>.delayed(latency);
    final data = body is Map ? body.map((k, v) => MapEntry(k.toString(), v)) : <String, Object?>{};
    final route = '$method $path';
    AppLogger.d('mock', route);

    if (route == 'POST /auth/otp/request') {
      _phone = (data['phone'] as String?) ?? _phone;
      AppLogger.i('mock', '[MOCK OTP] use $otp');
      return _ok({'expiresInSeconds': 300});
    }
    if (route == 'POST /auth/otp/verify') {
      if (data['otp'] != otp) {
        return _err(401, 'INVALID_OTP', 'Incorrect OTP', {'remainingAttempts': 4});
      }
      final isNew = _user == null;
      _user ??= {'id': meId, 'phone': _phone, 'name': null, 'vehicleType': null, 'vehicleLabel': null, 'avatarColor': null};
      _ensureTrip();
      return _ok({..._tokens(), 'user': _user, 'isNewUser': isNew});
    }
    if (route == 'POST /auth/refresh') {
      return _ok(_tokens());
    }
    if (route == 'POST /auth/logout') {
      return _ok(null);
    }
    if (route == 'GET /users/me') {
      return _user == null ? _err(401, 'UNAUTHORIZED', 'login first') : _ok(_user);
    }
    if (route == 'PUT /users/me') {
      _user = {..._user ?? {'id': meId, 'phone': _phone}, ...data, 'vehicleLabel': data['vehicleLabel']};
      _convoy = null; // pick up the new name
      return _ok(_user);
    }
    if (route == 'GET /trips/active') {
      return _ok(_trip == null ? <Object?>[] : [_tripJson()]);
    }
    if (route == 'GET /trips/history') {
      return _ok({'content': _history, 'page': 0, 'size': 20, 'totalElements': _history.length, 'totalPages': 1, 'last': true});
    }
    if (route == 'POST /trips') {
      if (_trip != null) {
        return _err(409, 'ALREADY_IN_ACTIVE_TRIP', 'already in a trip');
      }
      _trip = _newTrip(name: (data['name'] as String?) ?? 'Mock convoy', destination: data);
      return _ok(_tripJson());
    }
    if (route == 'POST /trips/join') {
      if (_trip != null) {
        return _err(409, 'ALREADY_IN_ACTIVE_TRIP', 'already in a trip');
      }
      _ensureTrip();
      return _ok(_tripJson());
    }

    final m = RegExp(r'^/trips/([^/]+)(/.*)?$').firstMatch(path);
    if (m != null) {
      final id = m.group(1)!;
      final rest = m.group(2) ?? '';
      final trip = _trip;
      if (trip == null || trip['id'] != id) {
        final ended = _history.where((h) => h['id'] == id).firstOrNull;
        if (ended != null && method == 'GET' && rest.isEmpty) {
          return _ok(_endedTripJson(ended));
        }
        return _err(403, 'NOT_TRIP_MEMBER', 'not a member');
      }
      switch ('$method $rest') {
        case 'GET ':
          return _ok(_tripJson());
        case 'GET /locations':
          return _ok(convoy.members(DateTime.now().toUtc()));
        case 'POST /location':
          convoy.setMe((data['lat']! as num).toDouble(), (data['lng']! as num).toDouble(), (data['heading'] as num?)?.toDouble());
          return _ok({'status': 'ACCEPTED'});
        case 'POST /leave':
          _finishTrip();
          _closeAll(4003, 'LEFT_TRIP');
          return _ok(null);
        case 'POST /end':
          final json = _tripJson(status: 'ENDED');
          _finishTrip();
          _closeAll(4004, 'TRIP_ENDED', frame: '{"type":"TRIP_ENDED"}');
          return _ok(json);
        case 'POST /voice/token':
          return _ok({
            'livekitUrl': 'wss://mock.livekit.invalid',
            'token': mockJwt(validFor: const Duration(hours: 1)),
            'roomName': 'trip-${trip['id']}',
            'identity': meId,
            'expiresAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
          });
        case 'GET /voice/status':
          return _ok({'enabled': true, 'roomName': 'trip-${trip['id']}', 'exclusiveTalk': false, 'floorHolder': null, 'participants': <Object?>[]});
        case 'PUT /destination':
          trip['destinationName'] = data['destinationName'];
          trip['destinationLat'] = data['destinationLat'];
          trip['destinationLng'] = data['destinationLng'];
          return _ok(_tripJson());
      }
      final remove = RegExp(r'^/members/(.+)$').firstMatch(rest);
      if (method == 'DELETE' && remove != null) {
        convoy.riders.removeWhere((r) => r.id == remove.group(1));
        for (final c in _connections) {
          c.push(jsonEncode({'type': 'MEMBER_REMOVED', 'userId': remove.group(1), 'name': 'Rider'}));
        }
        return _ok(_tripJson());
      }
    }
    return _err(404, 'NOT_FOUND', 'mock: $route not implemented');
  }

  void _ensureTrip() => _trip ??= _newTrip(
        name: 'Mock convoy: Mumbai to Pune',
        destination: {'destinationName': 'Pune', 'destinationLat': 18.5204, 'destinationLng': 73.8567},
      );

  Map<String, Object?> _newTrip({required String name, required Map<String, Object?> destination}) {
    _convoy = null;
    return {
      'id': tripId,
      'name': name,
      'code': 'MCK7X2',
      'createdAt': DateTime.now().toUtc().subtract(const Duration(minutes: 40)).toIso8601String(),
      'destinationName': destination['destinationName'],
      'destinationLat': destination['destinationLat'],
      'destinationLng': destination['destinationLng'],
    };
  }

  void _finishTrip() {
    final t = _trip;
    if (t != null) {
      _history.insert(0, _summary('${t['id']}-${_history.length}', t['name']! as String,
          t['destinationName'] as String?, DateTime.parse(t['createdAt']! as String), DateTime.now().difference(DateTime.parse(t['createdAt']! as String))));
    }
    _trip = null;
    _convoy = null;
  }

  Map<String, Object?> _tripJson({String status = 'ACTIVE'}) {
    final t = _trip!;
    final joined = t['createdAt'];
    final members = [
      {
        'userId': meId,
        'name': _user?['name'] ?? 'You',
        'vehicleType': _user?['vehicleType'] ?? 'BIKE',
        'vehicleLabel': _user?['vehicleLabel'],
        'avatarColor': _user?['avatarColor'] ?? '#F26B1D',
        'role': 'OWNER',
        'joinedAt': joined,
        'leftAt': null,
      },
      for (final r in convoy.riders)
        {
          'userId': r.id,
          'name': r.name,
          'vehicleType': r.vehicle,
          'vehicleLabel': null,
          'avatarColor': r.color,
          'role': 'MEMBER',
          'joinedAt': joined,
          'leftAt': null,
        },
    ];
    return {
      ...t,
      'status': status,
      'ownerId': meId,
      'endedAt': status == 'ENDED' ? DateTime.now().toUtc().toIso8601String() : null,
      'memberCount': members.length,
      'members': members,
    };
  }

  Map<String, Object?> _endedTripJson(Map<String, Object?> summary) => {
        ...summary,
        'code': 'OLD222',
        'destinationLat': null,
        'destinationLng': null,
        'memberCount': 1,
        'members': [
          {
            'userId': meId,
            'name': _user?['name'] ?? 'You',
            'vehicleType': 'BIKE',
            'avatarColor': '#F26B1D',
            'role': 'OWNER',
            'joinedAt': summary['createdAt'],
            'leftAt': summary['endedAt'],
          },
        ],
      };

  static Map<String, Object?> _summary(String id, String name, String? dest, DateTime start, Duration length) => {
        'id': id,
        'name': name,
        'status': 'ENDED',
        'ownerId': meId,
        'destinationName': dest,
        'createdAt': start.toIso8601String(),
        'endedAt': start.add(length).toIso8601String(),
      };

  Map<String, Object?> _tokens() {
    _tokenSerial++;
    return {'accessToken': mockJwt(serial: _tokenSerial), 'refreshToken': 'mock-refresh-$_tokenSerial', 'tokenType': 'Bearer', 'expiresIn': 900};
  }

  /// Unsigned JWT with a real `exp`, so the app's refresh logic behaves as in production.
  static String mockJwt({int serial = 0, Duration validFor = const Duration(minutes: 15)}) {
    String part(Map<String, Object> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    final exp = DateTime.now().add(validFor).millisecondsSinceEpoch ~/ 1000;
    return '${part({'alg': 'none'})}.${part({'sub': meId, 'exp': exp, 'n': serial})}.mock';
  }

  static ({int status, Object? body}) _ok(Object? data) => (status: 200, body: {'success': true, 'data': data, 'error': null});

  static ({int status, Object? body}) _err(int status, String code, String message, [Object? details]) => (
        status: status,
        body: {'success': false, 'data': null, 'error': {'code': code, 'message': message, 'details': details}},
      );
}

/// Serves REST calls from [MockBackend] through the app's real Dio stack.
class MockHttpAdapter implements HttpClientAdapter {
  MockHttpAdapter(this._backend);

  final MockBackend _backend;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final res = await _backend.handle(options.method, options.path, options.data);
    return ResponseBody.fromString(jsonEncode(res.body), res.status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// A simulated live socket: SNAPSHOT on connect, then one tick of the convoy per second.
class MockLiveConnection implements LiveConnection {
  MockLiveConnection(this._backend, this._convoy) {
    scheduleMicrotask(() => push(_convoy.snapshotFrame(DateTime.now().toUtc())));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      for (final f in _convoy.tick(DateTime.now().toUtc())) {
        push(f);
      }
    });
  }

  final MockBackend _backend;
  final MockConvoy _convoy;
  final _controller = StreamController<String>();
  late final Timer _timer;
  int? _closeCode;
  String? _closeReason;

  void push(String frame) {
    if (!_controller.isClosed) {
      _controller.add(frame);
    }
  }

  void serverClose(int code, String reason) {
    _closeCode = code;
    _closeReason = reason;
    _timer.cancel();
    unawaited(_controller.close());
  }

  @override
  Stream<String> get messages => _controller.stream;

  @override
  void send(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      return;
    }
    if (decoded['type'] == 'PING') {
      push('{"type":"PONG"}');
    } else if (decoded['type'] == 'LOCATION_UPDATE') {
      _convoy.setMe((decoded['lat']! as num).toDouble(), (decoded['lng']! as num).toDouble(),
          (decoded['heading'] as num?)?.toDouble());
    }
  }

  @override
  Future<void> close([int? code, String? reason]) async {
    _closeCode = code ?? 1000;
    _closeReason = reason;
    _timer.cancel();
    _backend._connections.remove(this);
    await _controller.close();
  }

  @override
  int? get closeCode => _closeCode;

  @override
  String? get closeReason => _closeReason;
}
