import 'dart:io';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:quinco/src/app.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/api/system.dart';
import 'package:quinco/src/rust/frb_generated.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/app_paths.dart';
import 'package:quinco/src/services/history_archive_service.dart';
import 'package:quinco/src/services/image_store.dart';
import 'package:quinco/src/state/settings_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? bootstrapError;
  try {
    await RustLib.init();
    await AppFlowyEditorLocalizations.load(
      AppLocalizations.editorLocaleFor(AppLocalizations.defaultLocale),
    );
    await migrateLegacyAppDataDir();
    final dbDir = Directory(await resolveAppDataDir());
    if (!dbDir.existsSync()) {
      dbDir.createSync(recursive: true);
    }
    final dbPath = '${dbDir.path}/quinco.db';
    await initDbPath(path: dbPath);
    await ImageStore.create();
  } catch (e, st) {
    log.error('应用初始化失败', tag: 'Bootstrap', error: e, stackTrace: st);
    bootstrapError = describeError(e);
  }

  if (bootstrapError != null) {
    runApp(QuincoFatalErrorApp(message: bootstrapError));
    return;
  }

  final settings = SettingsController();
  await settings.load();

  HistoryArchiveService().start();

  runApp(QuincoApp(settings: settings));
}

class QuincoFatalErrorApp extends StatelessWidget {
  const QuincoFatalErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.instance ?? const AppLocalizationsZh();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(useMaterial3: true),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        AppLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: l10n.locale,
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.bootstrapFailed,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(message, style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 8),
                  Text(
                    l10n.bootstrapHint,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
