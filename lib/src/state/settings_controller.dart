import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:path/path.dart' as p;
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/repositories/settings_repository.dart';
import 'package:quinco/src/rust/common/settings.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/app_paths.dart';
import 'package:quinco/src/services/backup_settings_store.dart';
import 'package:quinco/src/services/language_store.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' show ThemeMode;

enum AppLanguage { chinese, english }

class SettingsController extends ChangeNotifier {
  SettingsController({
    AppSettings? initial,
    SettingsRepository? settingsRepository,
    LanguageStore? languageStore,
    BackupSettingsStore? backupSettingsStore,
  }) : _settings = initial ?? const AppSettings(theme: AppTheme.system),
       _repository = settingsRepository ?? Repositories.frb.settings,
       _languageStore = languageStore ?? const LanguageStore(),
       _backupSettingsStore =
           backupSettingsStore ?? const BackupSettingsStore();

  final SettingsRepository _repository;
  final LanguageStore _languageStore;
  final BackupSettingsStore _backupSettingsStore;

  AppSettings _settings;

  AppLanguage _language = AppLanguage.chinese;

  String? _customBackupDirectory;

  String? _error;

  AppSettings get settings => _settings;

  AppLanguage get language => _language;

  Locale get locale => switch (_language) {
    AppLanguage.chinese => const Locale('zh'),
    AppLanguage.english => const Locale('en'),
  };

  AppLocalizations get l10n => AppLocalizations.fromLocale(locale);

  String? get error => _error;

  ThemeMode get themeMode => switch (_settings.theme) {
    AppTheme.system => ThemeMode.system,
    AppTheme.light => ThemeMode.light,
    AppTheme.dark => ThemeMode.dark,
  };

  String get backupDirectory {
    final custom = _customBackupDirectory;
    if (custom != null && custom.isNotEmpty) return custom;
    final base = appDataDirSync;
    return base == null ? '' : p.join(base, 'backup');
  }

  Future<void> load() async {
    final l10n = this.l10n;
    try {
      _settings = await _repository.load();
      _error = null;
    } catch (e, st) {
      log.error('加载设置', tag: 'SettingsController', error: e, stackTrace: st);
      _error = e is AppException ? e.userMessage : l10n.loadSettingsFailed;
    }
    final stored = await _languageStore.load();
    if (stored != null) {
      _language = stored;
    }
    _customBackupDirectory = await _backupSettingsStore.loadCustomDirectory();
    await _syncEditorLocalizations();
    AppLocalizations.instance = l10n;
    notifyListeners();
  }

  Future<void> setTheme(AppTheme theme) async {
    try {
      _settings = await _repository.setTheme(theme);
      _error = null;
    } catch (e, st) {
      log.error('保存主题', tag: 'SettingsController', error: e, stackTrace: st);
      _error = e is AppException ? e.userMessage : l10n.saveSettingsFailed;
    }
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (_language == language) return;
    _language = language;
    AppLocalizations.instance = l10n;
    notifyListeners();
    await _syncEditorLocalizations();
    await _languageStore.save(language);
  }

  Future<void> setBackupDirectory(String? directory) async {
    final trimmed = directory?.trim();
    final normalized = (trimmed == null || trimmed.isEmpty)
        ? null
        : p.normalize(trimmed);
    await _backupSettingsStore.saveCustomDirectory(normalized);
    _customBackupDirectory = normalized;
    notifyListeners();
  }

  Future<void> resetBackupDirectory() => setBackupDirectory(null);

  Future<void> _syncEditorLocalizations() async {
    try {
      await AppFlowyEditorLocalizations.load(
        AppLocalizations.editorLocaleFor(locale),
      );
    } catch (e) {
      log.warn('切换编辑器语言失败', tag: 'SettingsController', error: e);
    }
  }
}
