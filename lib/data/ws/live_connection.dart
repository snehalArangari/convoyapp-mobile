import 'dart:async';
import 'dart:io' show WebSocketException;

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// One open WebSocket. Kept as a small interface so the socket manager can be tested with fakes and mock mode can
/// plug in a simulated server.
abstract interface class LiveConnection {
  Stream<String> get messages;

  void send(String text);

  Future<void> close([int? code, String? reason]);

  /// Available after [messages] is done.
  int? get closeCode;

  String? get closeReason;
}

/// The server refused the WebSocket upgrade (401 bad token, 403 not a member / trip not active).
class LiveHandshakeException implements Exception {
  const LiveHandshakeException(this.statusCode);

  final int? statusCode;

  @override
  String toString() => 'LiveHandshakeException($statusCode)';
}

typedef LiveConnector = Future<LiveConnection> Function(Uri uri);

/// Real connector (dart:io WebSocket via web_socket_channel). Works on Android and iOS.
Future<LiveConnection> connectIo(Uri uri) async {
  final channel = IOWebSocketChannel.connect(uri, connectTimeout: const Duration(seconds: 10));
  try {
    await channel.ready;
  } on WebSocketChannelException catch (e) {
    throw LiveHandshakeException(_statusFrom(e.inner));
  } on WebSocketException catch (e) {
    throw LiveHandshakeException(_statusFrom(e));
  }
  return _ChannelConnection(channel);
}

/// dart:io reports a refused upgrade as "... was not upgraded to websocket, HTTP status code: 403".
int? _statusFrom(Object? error) {
  final match = RegExp(r'status code: (\d{3})').firstMatch(error?.toString() ?? '');
  return match == null ? null : int.parse(match.group(1)!);
}

class _ChannelConnection implements LiveConnection {
  _ChannelConnection(this._channel);

  final WebSocketChannel _channel;

  @override
  Stream<String> get messages => _channel.stream.where((m) => m is String).cast<String>();

  @override
  void send(String text) => _channel.sink.add(text);

  @override
  Future<void> close([int? code, String? reason]) async => _channel.sink.close(code, reason);

  @override
  int? get closeCode => _channel.closeCode;

  @override
  String? get closeReason => _channel.closeReason;
}
