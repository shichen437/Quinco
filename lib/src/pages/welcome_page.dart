import 'package:flutter/widgets.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/services/app_shortcuts.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, this.onGetStarted});

  final VoidCallback? onGetStarted;

  static const List<AppShortcutId> _shortcutIds = [
    AppShortcutId.newDocument,
    AppShortcutId.allDocuments,
    AppShortcutId.searchPanel,
    AppShortcutId.graph,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                l10n.welcomeTitle,
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 4,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.appName,
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 36),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  for (final id in _shortcutIds)
                    _WelcomeShortcutCard(
                      label: _shortcutLabel(id, l10n),
                      shortcut: _shortcutForKey(id),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                l10n.welcomeMoreShortcuts,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
              if (onGetStarted != null) ...[
                const SizedBox(height: 28),
                Button.primary(
                  onPressed: onGetStarted,
                  child: Text(l10n.welcomeStart),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  AppShortcut _shortcutForKey(AppShortcutId id) =>
      AppShortcut.values.firstWhere((s) => s.id == id);

  String _shortcutLabel(AppShortcutId id, AppLocalizations l10n) =>
      switch (id) {
        AppShortcutId.newDocument => l10n.shortcutNewDocument,
        AppShortcutId.allDocuments => l10n.shortcutAllDocuments,
        AppShortcutId.searchPanel => l10n.shortcutSearchPanel,
        AppShortcutId.graph => l10n.shortcutGraph,
        _ => '',
      };
}

class _WelcomeShortcutCard extends StatelessWidget {
  const _WelcomeShortcutCard({required this.label, required this.shortcut});

  final String label;
  final AppShortcut shortcut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 228,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.accent.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                _WelcomeKeyCap(
                  label: i == 2 ? shortcut.keyLabel : (i == 0 ? '⌘' : '⌥'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _WelcomeKeyCap extends StatelessWidget {
  const _WelcomeKeyCap({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.accent,
        borderRadius: BorderRadius.circular(theme.radiusSm),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: theme.colorScheme.mutedForeground,
        ),
      ),
    );
  }
}
