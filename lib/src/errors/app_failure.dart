import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/common/error.dart';

class AppException implements Exception {
  const AppException(this.userMessage, {this.cause});

  final String userMessage;

  final Object? cause;

  @override
  String toString() => userMessage;
}

String describeError(Object error, [AppLocalizations? l10n]) {
  final strings = l10n ?? AppLocalizations.instance ?? const AppLocalizationsZh();
  if (error is AppException) return error.userMessage;
  if (error is AppError) return _describeAppError(error, strings);
  return strings.errorOperationFailed;
}

String _describeAppError(AppError error, AppLocalizations l10n) {
  switch (error.code) {
    case 'not_found':
      return l10n.errorContentNotFound;
    case 'already_exists':
      return l10n.errorDuplicateName;
    case 'invalid':
      final message = error.message.trim();
      return message.isEmpty ? l10n.errorInvalidInput : message;
    case 'database':
    case 'db_open':
      return l10n.errorStorageIO;
    case 'settings':
      return l10n.errorSettingsSave;
    case 'no_current_workspace':
      return l10n.errorNoWorkspace;
    default:
      final message = error.message.trim();
      if (message.isEmpty) return l10n.errorOperationFailed;
      if (_looksLikeRawSystemMessage(message)) return l10n.errorParseRaw;
      return message;
  }
}

bool _looksLikeRawSystemMessage(String message) {
  final lower = message.toLowerCase();
  return lower.contains('constraint failed') ||
      lower.contains('syntax error') ||
      lower.contains('no such table') ||
      lower.contains('disk i/o error');
}
