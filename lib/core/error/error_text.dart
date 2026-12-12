import '../../l10n/app_localizations.dart';
import '../network/api_exception.dart';

/// Turns any error into a short, friendly, localized sentence. Screens can special-case codes before falling back
/// to this.
abstract final class ErrorText {
  static String of(AppLocalizations l10n, Object error) {
    if (error is! ApiException) {
      return l10n.errorUnexpected;
    }
    switch (error.code) {
      case 'OTP_RATE_LIMITED':
        return l10n.errorOtpRateLimited(_minutes(error.retryAfterSeconds));
      case 'OTP_BLOCKED':
        return l10n.errorOtpBlocked(_minutes(error.retryAfterSeconds));
      case 'INVALID_OTP':
        final left = error.remainingAttempts;
        return left == null ? l10n.errorOtpWrong : l10n.errorOtpWrongAttempts(left);
      case 'OTP_EXPIRED':
        return l10n.errorOtpExpired;
      case 'VALIDATION_FAILED':
        return l10n.errorValidation;
      case 'TRIP_NOT_FOUND':
        return l10n.errorTripNotFound;
      case 'TRIP_ENDED':
        return l10n.errorTripEnded;
      case 'ALREADY_MEMBER':
        return l10n.errorAlreadyMember;
      case 'ALREADY_IN_ACTIVE_TRIP':
        return l10n.errorAlreadyInActiveTrip;
      case 'TRIP_FULL':
        return l10n.errorTripFull(_int(error.detailsMap['maxMembers']) ?? 20);
      case 'NOT_TRIP_MEMBER':
        return l10n.errorNotTripMember;
      case 'NOT_TRIP_OWNER':
        return l10n.errorNotTripOwner;
      case 'CANNOT_REMOVE_SELF':
        return l10n.errorCannotRemoveSelf;
      case 'MEMBER_NOT_FOUND':
        return l10n.errorMemberNotFound;
    }
    return switch (error.kind) {
      ApiErrorKind.network => l10n.errorNoInternet,
      ApiErrorKind.timeout => l10n.errorTimeout,
      ApiErrorKind.unauthorized => l10n.errorSessionExpired,
      ApiErrorKind.rateLimited => l10n.errorRateLimited,
      ApiErrorKind.server => l10n.errorServer,
      ApiErrorKind.forbidden => l10n.errorForbidden,
      ApiErrorKind.notFound => l10n.errorNotFound,
      _ => l10n.errorUnexpected,
    };
  }

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  /// Rounds up to whole minutes (at least 1).
  static int _minutes(int? seconds) => seconds == null || seconds <= 60 ? 1 : (seconds / 60).ceil();
}
