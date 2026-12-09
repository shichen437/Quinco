import 'package:flutter/services.dart';

import 'package:quinco/src/l10n/app_localizations.dart';

enum AppShortcutId {
  workbench,
  allDocuments,
  newDocument,
  searchPanel,
  graph,
  journals,
  toggleSidebar,
  toggleSettings,
  goBack,
  goForward,
}

class AppShortcut {
  const AppShortcut({
    required this.id,
    required this.logicalKey,
    required this.labelKey,
  });

  final AppShortcutId id;

  final LogicalKeyboardKey logicalKey;

  final String labelKey;

  String label(AppLocalizations l10n) => l10n[labelKey];

  String get keyLabel => logicalKey.keyLabel;

  static const List<AppShortcut> values = <AppShortcut>[
    AppShortcut(
      id: AppShortcutId.workbench,
      logicalKey: LogicalKeyboardKey.keyH,
      labelKey: 'shortcutWorkbench',
    ),
    AppShortcut(
      id: AppShortcutId.allDocuments,
      logicalKey: LogicalKeyboardKey.keyA,
      labelKey: 'shortcutAllDocuments',
    ),
    AppShortcut(
      id: AppShortcutId.newDocument,
      logicalKey: LogicalKeyboardKey.keyN,
      labelKey: 'shortcutNewDocument',
    ),
    AppShortcut(
      id: AppShortcutId.searchPanel,
      logicalKey: LogicalKeyboardKey.keyQ,
      labelKey: 'shortcutSearchPanel',
    ),
    AppShortcut(
      id: AppShortcutId.graph,
      logicalKey: LogicalKeyboardKey.keyG,
      labelKey: 'shortcutGraph',
    ),
    AppShortcut(
      id: AppShortcutId.journals,
      logicalKey: LogicalKeyboardKey.keyJ,
      labelKey: 'shortcutJournals',
    ),
    AppShortcut(
      id: AppShortcutId.toggleSidebar,
      logicalKey: LogicalKeyboardKey.keyT,
      labelKey: 'shortcutToggleSidebar',
    ),
    AppShortcut(
      id: AppShortcutId.toggleSettings,
      logicalKey: LogicalKeyboardKey.keyE,
      labelKey: 'shortcutToggleSettings',
    ),
    AppShortcut(
      id: AppShortcutId.goBack,
      logicalKey: LogicalKeyboardKey.keyB,
      labelKey: 'shortcutBack',
    ),
    AppShortcut(
      id: AppShortcutId.goForward,
      logicalKey: LogicalKeyboardKey.keyP,
      labelKey: 'shortcutForward',
    ),
  ];

  static AppShortcut? forLogicalKey(LogicalKeyboardKey key) {
    for (final shortcut in values) {
      if (shortcut.logicalKey == key) return shortcut;
    }
    return null;
  }
}
