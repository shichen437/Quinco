import 'package:quinco/src/backend/quinco_backend.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/rust/common/settings.dart';
import 'package:quinco/src/services/app_logger.dart';

class SettingsRepository {
  SettingsRepository(this._backend);

  final QuincoBackend _backend;

  Future<AppSettings> load() =>
      _guard(() => _backend.settingsLoad(), action: '加载设置');

  Future<AppSettings> setTheme(AppTheme theme) => _guard(
        () => _backend.settingsSetTheme(theme: theme),
        action: '保存主题',
      );

  Future<T> _guard<T>(Future<T> Function() actionCall, {required String action}) async {
    try {
      return await actionCall();
    } catch (e, st) {
      log.error(action, tag: 'SettingsRepository', error: e, stackTrace: st);
      throw AppException(describeError(e), cause: e);
    }
  }
}
