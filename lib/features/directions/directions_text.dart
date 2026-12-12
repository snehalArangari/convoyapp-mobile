import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'route_models.dart';

/// "Turn left onto MG Road", "At the roundabout, take exit 2", "Arrive at Lonavala" (pure, unit-tested).
String instructionText(AppLocalizations l10n, RouteStep step, {required String destinationName}) {
  final road = step.road;
  final dir = step.direction;
  switch (step.kind) {
    case ManeuverKind.depart:
      return road == null ? l10n.navStart : l10n.navStartOnto(road);
    case ManeuverKind.arrive:
      return l10n.navArrive(destinationName);
    case ManeuverKind.uturn:
      return l10n.navUturn;
    case ManeuverKind.roundabout:
      final exit = step.exit;
      if (exit != null) {
        return road == null ? l10n.navRoundaboutExit(exit) : l10n.navRoundaboutExitOnto(exit, road);
      }
      return road == null ? l10n.navRoundabout : l10n.navRoundaboutOnto(road);
    case ManeuverKind.merge:
      return road == null ? l10n.navMerge : l10n.navMergeOnto(road);
    case ManeuverKind.rampOn:
      return road == null ? l10n.navRampOn : l10n.navRampOnOnto(road);
    case ManeuverKind.rampOff:
      return road == null ? l10n.navRampOff : l10n.navRampOffOnto(road);
    case ManeuverKind.fork:
      final side = _isLeft(dir) ? l10n.navDirLeft : l10n.navDirRight;
      return road == null ? l10n.navKeep(side) : l10n.navKeepOnto(side, road);
    case ManeuverKind.turn:
      if (dir != null && dir != TurnDirection.straight) {
        final word = directionWord(l10n, dir);
        return road == null ? l10n.navTurn(word) : l10n.navTurnOnto(word, road);
      }
      return road == null ? l10n.navContinue : l10n.navContinueOnto(road);
    case ManeuverKind.continueOn:
      return road == null ? l10n.navContinue : l10n.navContinueOnto(road);
  }
}

String directionWord(AppLocalizations l10n, TurnDirection d) => switch (d) {
  TurnDirection.straight => l10n.navDirStraight,
  TurnDirection.slightLeft => l10n.navDirSlightLeft,
  TurnDirection.left => l10n.navDirLeft,
  TurnDirection.sharpLeft => l10n.navDirSharpLeft,
  TurnDirection.slightRight => l10n.navDirSlightRight,
  TurnDirection.right => l10n.navDirRight,
  TurnDirection.sharpRight => l10n.navDirSharpRight,
};

bool _isLeft(TurnDirection? d) =>
    d == TurnDirection.left || d == TurnDirection.slightLeft || d == TurnDirection.sharpLeft;

/// The arrow for a maneuver, like in other navigation apps.
IconData maneuverIcon(RouteStep step) {
  final d = step.direction;
  final left = _isLeft(d);
  switch (step.kind) {
    case ManeuverKind.depart:
      return Icons.navigation;
    case ManeuverKind.arrive:
      return Icons.flag;
    case ManeuverKind.uturn:
      return Icons.u_turn_left;
    case ManeuverKind.roundabout:
      return left ? Icons.roundabout_left : Icons.roundabout_right;
    case ManeuverKind.merge:
      return Icons.merge;
    case ManeuverKind.rampOn:
    case ManeuverKind.rampOff:
      return left ? Icons.ramp_left : Icons.ramp_right;
    case ManeuverKind.fork:
      return left ? Icons.fork_left : Icons.fork_right;
    case ManeuverKind.turn:
    case ManeuverKind.continueOn:
      return switch (d) {
        TurnDirection.slightLeft => Icons.turn_slight_left,
        TurnDirection.left => Icons.turn_left,
        TurnDirection.sharpLeft => Icons.turn_sharp_left,
        TurnDirection.slightRight => Icons.turn_slight_right,
        TurnDirection.right => Icons.turn_right,
        TurnDirection.sharpRight => Icons.turn_sharp_right,
        TurnDirection.straight || null => Icons.straight,
      };
  }
}
