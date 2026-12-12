import 'dart:async';

import '../../core/logging/app_logger.dart';
import '../../core/network/api_exception.dart';
import '../../domain/entities/live.dart';
import 'backoff.dart';
import 'live_connection.dart';
import 'live_protocol.dart';
import 'live_scheduler.dart';

enum LiveLinkState {
  /// First connection attempt.
  connecting,
  connected,

  /// Lost the connection; retrying with backoff.
  reconnecting,

  /// No network; waiting for connectivity to return.
  offline,

  /// Stopped for good (see [LiveTerminalReason]).
  closed,
}

/// Why the live connection ended permanently. The UI navigates home with a matching message.
enum LiveTerminalReason {
  /// Close 4003 REMOVED_FROM_TRIP.
  removed,

  /// Close 4003 LEFT_TRIP.
  left,

  /// TRIP_ENDED / close 4004.
  tripEnded,

  /// Handshake 403: not an active member of an ACTIVE trip.
  notMember,

  /// Refresh token rejected: the user must log in again.
  sessionExpired,

  /// [LiveSocket.dispose] was called.
  stopped,
}

class LiveLinkStatus {
  const LiveLinkStatus(this.state, {this.terminal, this.attempt = 0});

  final LiveLinkState state;
  final LiveTerminalReason? terminal;
  final int attempt;

  bool get isConnected => state == LiveLinkState.connected;

  @override
  String toString() => 'LiveLinkStatus(${state.name}${terminal == null ? '' : ', ${terminal!.name}'}, attempt $attempt)';
}

/// Returns an access token for the handshake; [forceRefresh] after a 401 / close 4001.
typedef TokenSource = Future<String> Function({required bool forceRefresh});

/// Manages the live WebSocket of one trip:
/// * fresh access token before every (re)connect, forced refresh after 401 / close 4001 (TOKEN_EXPIRED);
/// * reconnect with exponential backoff + full jitter; immediate retry when the network comes back;
/// * PING every 25 s (server closes idle sockets after 90 s); reconnect if nothing arrived for 70 s;
/// * terminal close codes: 4003 removed/left, 4004 trip ended, handshake 403 -> no reconnect.
class LiveSocket {
  LiveSocket({
    required this._wsBase,
    required this.tripId,
    required this._connector,
    required this._tokens,
    this._scheduler = const RealLiveScheduler(),
    Backoff? backoff,
    this._online,
    this.pingInterval = const Duration(seconds: 25),
    this.silenceTimeout = const Duration(seconds: 70),
  }) : _backoff = backoff ?? Backoff();

  static const closeTokenExpired = 4001;
  static const closeRemovedOrLeft = 4003;
  static const closeTripEnded = 4004;
  static const closeIdle = 4008;

  final String tripId;
  final Duration pingInterval;
  final Duration silenceTimeout;
  final Uri _wsBase;
  final LiveConnector _connector;
  final TokenSource _tokens;
  final LiveScheduler _scheduler;
  final Backoff _backoff;
  final Stream<bool>? _online;

  final _events = StreamController<LiveEvent>.broadcast();
  final _statusController = StreamController<LiveLinkStatus>.broadcast();

  LiveLinkStatus _status = const LiveLinkStatus(LiveLinkState.connecting);
  LiveConnection? _conn;
  StreamSubscription<String>? _messagesSub;
  StreamSubscription<bool>? _onlineSub;
  LiveTimer? _retryTimer;
  LiveTimer? _pingTimer;
  DateTime _lastMessageAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _started = false;
  bool _connecting = false;
  bool _everConnected = false;
  bool _refreshNext = false;
  bool _isOffline = false;

  Stream<LiveEvent> get events => _events.stream;

  Stream<LiveLinkStatus> get statusChanges => _statusController.stream;

  LiveLinkStatus get status => _status;

  bool get _closedForGood => _status.state == LiveLinkState.closed;

  void start() {
    if (_started) {
      return;
    }
    _started = true;
    _onlineSub = _online?.listen(_onConnectivity);
    unawaited(_connect());
  }

  /// Sends a location fix if connected; returns false so the caller can use the REST fallback.
  bool sendLocation(LocationFix fix) {
    final conn = _conn;
    if (conn == null || !_status.isConnected) {
      return false;
    }
    try {
      conn.send(LiveProtocol.locationUpdate(fix));
      return true;
    } on Object catch (e) {
      AppLogger.w('live', 'send failed', e);
      return false;
    }
  }

  Future<void> dispose() async {
    if (_closedForGood && _status.terminal == LiveTerminalReason.stopped) {
      return;
    }
    await _terminate(LiveTerminalReason.stopped);
    await _onlineSub?.cancel();
    await _events.close();
    await _statusController.close();
  }

  // ------------------------------------------------------------------ connecting

  Future<void> _connect() async {
    if (_closedForGood || _connecting || _conn != null) {
      return;
    }
    _connecting = true;
    _retryTimer?.cancel();
    _setStatus(LiveLinkStatus(
      _everConnected ? LiveLinkState.reconnecting : LiveLinkState.connecting,
      attempt: _backoff.attempt,
    ));
    final force = _refreshNext;
    _refreshNext = false;
    try {
      final token = await _tokens(forceRefresh: force);
      final uri = _wsBase.replace(path: '/ws/v1/trips/$tripId/live', queryParameters: {'token': token});
      final conn = await _connector(uri);
      if (_closedForGood) {
        await conn.close(1000, 'stopped');
        return;
      }
      _attach(conn);
    } on LiveHandshakeException catch (e) {
      AppLogger.i('live', 'handshake refused: ${e.statusCode}');
      if (e.statusCode == 403) {
        await _terminate(LiveTerminalReason.notMember);
      } else if (e.statusCode == 401 && !force) {
        _refreshNext = true;
        _scheduleRetry(Duration.zero);
      } else {
        _scheduleRetry();
      }
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.unauthorized) {
        await _terminate(LiveTerminalReason.sessionExpired);
      } else {
        _scheduleRetry();
      }
    } on Object catch (e) {
      AppLogger.d('live', 'connect failed: ${e.runtimeType}');
      _scheduleRetry();
    } finally {
      _connecting = false;
    }
  }

  void _attach(LiveConnection conn) {
    _conn = conn;
    _everConnected = true;
    _backoff.reset();
    _lastMessageAt = _scheduler.now();
    _setStatus(const LiveLinkStatus(LiveLinkState.connected));
    AppLogger.i('live', 'connected to trip $tripId');
    _messagesSub = conn.messages.listen(
      _onMessage,
      onDone: () => _onClosed(conn),
      onError: (Object e) => AppLogger.d('live', 'socket error: ${e.runtimeType}'),
    );
    _pingTimer = _scheduler.every(pingInterval, _onPingTick);
  }

  void _onMessage(String frame) {
    _lastMessageAt = _scheduler.now();
    final LiveEvent event;
    try {
      event = LiveProtocol.parse(frame);
    } on Object catch (e) {
      AppLogger.w('live', 'unparseable frame ignored', e);
      return;
    }
    if (event is PongEvent || event is UnknownEvent) {
      return;
    }
    if (event is ServerErrorEvent) {
      AppLogger.i('live', 'server error ${event.code}: ${event.message}');
    }
    if (!_events.isClosed) {
      _events.add(event);
    }
  }

  void _onPingTick() {
    final conn = _conn;
    if (conn == null) {
      return;
    }
    if (_scheduler.now().difference(_lastMessageAt) > silenceTimeout) {
      AppLogger.i('live', 'no data for ${silenceTimeout.inSeconds}s, reconnecting');
      _detach();
      unawaited(conn.close(4000, 'silence'));
      _scheduleRetry(Duration.zero);
      return;
    }
    try {
      conn.send(LiveProtocol.ping);
    } on Object {
      // the done handler reconnects
    }
  }

  void _onClosed(LiveConnection conn) {
    if (!identical(conn, _conn)) {
      return; // an old connection we already replaced
    }
    _detach();
    if (_closedForGood) {
      return;
    }
    final code = conn.closeCode;
    AppLogger.i('live', 'closed: code=$code reason=${conn.closeReason}');
    switch (code) {
      case closeTokenExpired:
        _refreshNext = true;
        _scheduleRetry(Duration.zero);
      case closeRemovedOrLeft:
        unawaited(_terminate(conn.closeReason == 'LEFT_TRIP' ? LiveTerminalReason.left : LiveTerminalReason.removed));
      case closeTripEnded:
        unawaited(_terminate(LiveTerminalReason.tripEnded));
      default:
        _scheduleRetry(); // 4008 idle, 1001 server restart, 1006 network drop, ...
    }
  }

  void _detach() {
    _pingTimer?.cancel();
    _pingTimer = null;
    unawaited(_messagesSub?.cancel());
    _messagesSub = null;
    _conn = null;
  }

  void _scheduleRetry([Duration? delay]) {
    if (_closedForGood) {
      return;
    }
    if (_isOffline) {
      _setStatus(LiveLinkStatus(LiveLinkState.offline, attempt: _backoff.attempt));
      return; // _onConnectivity reconnects when the network is back
    }
    final wait = delay ?? _backoff.next();
    _setStatus(LiveLinkStatus(LiveLinkState.reconnecting, attempt: _backoff.attempt));
    _retryTimer?.cancel();
    _retryTimer = _scheduler.after(wait, () => unawaited(_connect()));
  }

  void _onConnectivity(bool online) {
    final wasOffline = _isOffline;
    _isOffline = !online;
    if (_closedForGood) {
      return;
    }
    if (!online && _conn == null) {
      _retryTimer?.cancel();
      _setStatus(LiveLinkStatus(LiveLinkState.offline, attempt: _backoff.attempt));
    } else if (online && wasOffline && _conn == null) {
      _backoff.reset();
      unawaited(_connect());
    }
  }

  Future<void> _terminate(LiveTerminalReason reason) async {
    if (_closedForGood) {
      return;
    }
    _retryTimer?.cancel();
    final conn = _conn;
    _detach();
    _setStatus(LiveLinkStatus(LiveLinkState.closed, terminal: reason));
    AppLogger.i('live', 'stopped: ${reason.name}');
    if (conn != null) {
      await conn.close(1000, reason.name);
    }
  }

  void _setStatus(LiveLinkStatus status) {
    _status = status;
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
  }
}
