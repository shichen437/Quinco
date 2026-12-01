import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/pages/home_page.dart';
import 'package:quinco/src/state/settings_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

class QuincoApp extends StatelessWidget {
  const QuincoApp({super.key, required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final mode = settings.themeMode;
        final systemDark =
            View.of(context).platformDispatcher.platformBrightness ==
            material.Brightness.dark;
        final isDark =
            mode == ThemeMode.dark || (mode == ThemeMode.system && systemDark);
        final colorScheme =
            (isDark ? const ThemeData.dark() : const ThemeData()).colorScheme;
        final locale = AppLocalizations.editorLocaleFor(settings.locale);

        return material.Theme(
          data: material.ThemeData(
            brightness: isDark
                ? material.Brightness.dark
                : material.Brightness.light,
            colorScheme: material.ColorScheme(
              brightness: isDark
                  ? material.Brightness.dark
                  : material.Brightness.light,
              primary: colorScheme.primary,
              onPrimary: colorScheme.primaryForeground,
              secondary: colorScheme.secondary,
              onSecondary: colorScheme.secondaryForeground,
              surface: colorScheme.background,
              onSurface: colorScheme.foreground,
              error: colorScheme.destructive,
              onError: colorScheme.destructive,
              outline: colorScheme.border,
            ),
          ),
          child: ShadcnApp(
            title: 'Quinco',
            debugShowCheckedModeBanner: false,
            themeMode: mode,
            theme: const ThemeData(),
            darkTheme: const ThemeData.dark(),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              AppFlowyEditorLocalizations.delegate,
              AppLocalizations.delegate,
            ],
            home: HomePage(settings: settings),
          ),
        );
      },
    );
  }
}
