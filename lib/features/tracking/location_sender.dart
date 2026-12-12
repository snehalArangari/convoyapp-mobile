import '../../core/logging/app_logger.dart';
import '../../core/network/api_exception.dart';
import '../../domain/entities/live.dart';

enum SendChannel {
  /// LOCATION_UPDATE over the live WebSocket.
  socket,

  /// POST /trips/{id}/location while the socket is down.
  rest,

  /// Offline: kept as the single pending fix (older pending fixes are replaced, not queued).
  buffered,

  /// The server rejected it (e.g. STALE_UPDATE) or it was too old to send.
  dropped,
}

/// Sends fixes over the socket, falls back to REST when the socket is down, and keeps only the LATEST fix while
/// offline. A buffered fix is sent on [flush] only if it is still fresh (the server rejects fixes older than 60 s).
class LocationSender {
  LocationSender({
    required bool Function(LocationFix fix) sendOverSocket,
    required Future<String> Function(LocationFix fix) postOverRest,
    DateTime Function()? now,
  })  : _socket = sendOverSocket,
        _rest = postOverRest,
        _now = now ?? (() => DateTime.now().toUtc());

  final bool Function(LocationFix fix) _socket;
  final Future<String> Function(LocationFix fix) _rest;
  final DateTime Function() _now;

  LocationFix? _pending;
  bool online = true;

  LocationFix? get pending => _pending;

  Future<SendChannel> send(LocationFix fix) async {
    if (_socket(fix)) {
      _pending = null;
      return SendChannel.socket;
    }
    if (!online) {
      _pending = fix;
      return SendChannel.buffered;
    }
    try {
      await _rest(fix);
      _pending = null;
      return SendChannel.rest;
    } on ApiException catch (e) {
      if (e.isNetworkProblem || e.kind == ApiErrorKind.server) {
        _pending = fix;
        return SendChannel.buffered;
      }
      AppLogger.i('tracking', 'fix rejected: ${e.code}');
      return SendChannel.dropped; // 400 STALE_UPDATE, 403 not a member, ...
    }
  }

  /// Retries the buffered fix (socket reconnected / network back). Stale fixes are discarded.
  Future<SendChannel?> flush() async {
    final fix = _pending;
    if (fix == null) {
      return null;
    }
    if (!fix.isFreshAt(_now())) {
      _pending = null;
      return SendChannel.dropped;
    }
    return send(fix);
  }
}
