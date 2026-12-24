import '../../l10n/app_localizations.dart';
import 'app_failure.dart';

/// Traduit une [AppFailure] en message localisé lisible pour le patient.
String failureMessage(AppLocalizations l, AppFailure failure) {
  switch (failure.code) {
    case 'INVALID_CREDENTIALS':
      return l.authInvalidCredentials;
    case 'EMAIL_TAKEN':
      return l.authEmailTaken;
  }
  return switch (failure) {
    NetworkFailure(timeout: true) => l.errorTimeout,
    NetworkFailure() => l.errorNetwork,
    UnauthenticatedFailure() => l.errorUnauthenticated,
    ForbiddenFailure() => l.errorForbidden,
    NotFoundFailure() => l.errorNotFound,
    ValidationFailure() => l.errorValidation,
    ServerFailure() => l.errorServer,
    ApiFailure(:final message) when message != null && message.isNotEmpty => message,
    _ => l.errorUnexpected,
  };
}
