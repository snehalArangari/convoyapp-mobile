/// Size tokens. Everything the rider touches on the move is big enough for gloves and a quick glance.
abstract final class AppSizes {
  /// Minimum touch target for any interactive control (Material minimum is 48; we use 56).
  static const double touchMin = 56;

  /// Push-to-talk button diameter (spec: >= 88 dp).
  static const double pttButton = 104;

  /// Map overlay buttons (fit all, follow me).
  static const double mapFab = 64;

  /// Minimum font size used on the live map.
  static const double mapMinFont = 16;

  static const double gapXs = 4;
  static const double gapS = 8;
  static const double gapM = 16;
  static const double gapL = 24;
  static const double gapXl = 32;

  static const double radius = 16;
  static const double maxContentWidth = 560;
}
