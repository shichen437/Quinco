import 'package:flutter/foundation.dart';

final AppLogger log = const AppLogger();

class AppLogger {
  const AppLogger();

  void debug(String message, {String? tag}) {
    _emit('DEBUG', tag, message);
  }

  void warn(String message, {String? tag, Object? error}) {
    _emit('WARN', tag, message, error);
  }

  void error(String message, {String? tag, Object? error, StackTrace? stackTrace}) {
    _emit('ERROR', tag, message, error, stackTrace);
  }

  void _emit(
    String level,
    String? tag,
    String message, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    if (!kDebugMode) return;
    final prefix = '[${tag ?? 'Quinco'}]';
    debugPrint('$prefix [$level] $message${error == null ? '' : ' :: $error'}');
    if (stackTrace != null) {
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
