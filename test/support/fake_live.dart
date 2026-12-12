import 'dart:async';
import 'dart:math' as math;

import 'package:convoyapp/data/ws/live_connection.dart';
import 'package:convoyapp/data/ws/live_scheduler.dart';

/// Manual clock: timers only fire inside [advance].
class FakeScheduler implements LiveScheduler {
  DateTime current = DateTime.utc(2026, 12, 6, 10);
  final List<_FakeTimer> _timers = [];

  @override
  DateTime now() => current;

  @override
  LiveTimer after(Duration delay, void Function() callback) => _add(delay, null, callback);

  @override
  LiveTimer every(Duration period, void Function() callback) => _add(period, period, callback);

  _FakeTimer _add(Duration delay, Duration? period, void Function() cb) {
    final t = _FakeTimer(current.add(delay), period, cb, _timers);
    _timers.add(t);
    return t;
  }

  /// Moves time forward, firing due timers in order.
  Future<void> advance(Duration d) async {
    final target = current.add(d);
    while (true) {
      final due = _timers.where((t) => !t.due.isAfter(target)).toList()..sort((a, b) => a.due.compareTo(b.due));
      if (due.isEmpty) {
        break;
      }
      final t = due.first;
      current = t.due;
      if (t.period == null) {
        _timers.remove(t);
      } else {
        t.due = t.due.add(t.period!);
      }
      t.callback();
      await settle();
    }
    current = target;
    await settle();
  }

  int get pending => _timers.length;
}

class _FakeTimer implements LiveTimer {
  _FakeTimer(this.due, this.period, this.callback, this._owner);

  DateTime due;
  final Duration? period;
  final void Function() callback;
  final List<_FakeTimer> _owner;

  @override
  void cancel() => _owner.remove(this);
}

/// Lets pending async work (token fetch, connect, stream delivery) run.
Future<void> settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class FakeConnection implements LiveConnection {
  final _controller = StreamController<String>();
  final List<String> sent = [];
  int? _closeCode;
  String? _closeReason;
  bool closedByClient = false;

  void serverSend(String frame) => _controller.add(frame);

  /// Server-side close (or a network drop when [code] is null).
  Future<void> serverClose([int? code, String? reason]) async {
    _closeCode = code;
    _closeReason = reason;
    await _controller.close();
  }

  @override
  Stream<String> get messages => _controller.stream;

  @override
  void send(String text) => sent.add(text);

  @override
  Future<void> close([int? code, String? reason]) async {
    closedByClient = true;
    _closeCode ??= code;
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }

  @override
  int? get closeCode => _closeCode;

  @override
  String? get closeReason => _closeReason;
}

/// Hands out queued connections / errors and records every URI.
class FakeConnector {
  final List<Object> _queue = [];
  final List<Uri> uris = [];
  final List<FakeConnection> opened = [];

  void willConnect([FakeConnection? c]) => _queue.add(c ?? FakeConnection());

  void willFail(Object error) => _queue.add(error);

  Future<LiveConnection> call(Uri uri) async {
    uris.add(uri);
    if (_queue.isEmpty) {
      throw const LiveHandshakeException(null);
    }
    final next = _queue.removeAt(0);
    if (next is FakeConnection) {
      opened.add(next);
      return next;
    }
    throw next;
  }
}

/// Random that always returns [value] for doubles (Backoff then waits exactly value * ceiling).
class FixedRandom implements math.Random {
  FixedRandom(this.value);

  final double value;

  @override
  double nextDouble() => value;

  @override
  int nextInt(int max) => (value * max).floor();

  @override
  bool nextBool() => value >= 0.5;
}
