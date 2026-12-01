import 'package:flutter/services.dart';

class WindowControls {
  WindowControls._();

  static const MethodChannel _channel = MethodChannel('quinco/window');

  static Future<void> close() => _invoke('close');

  static Future<void> minimize() => _invoke('minimize');

  static Future<void> maximize() => _invoke('maximize');

  static Future<void> dragStart() => _invoke('dragStart');

  static Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } catch (_) {
    }
  }
}
