import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone number being verified (set by the phone screen, read by the OTP screen).
class PendingLogin {
  const PendingLogin({required this.phone, required this.codeSentAt});

  final String phone;
  final DateTime codeSentAt;
}

class PendingLoginNotifier extends Notifier<PendingLogin?> {
  @override
  PendingLogin? build() => null;

  void set(PendingLogin login) => state = login;

  void clear() => state = null;
}

final pendingLoginProvider = NotifierProvider<PendingLoginNotifier, PendingLogin?>(PendingLoginNotifier.new);
