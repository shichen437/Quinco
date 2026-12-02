import 'package:flutter/widgets.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/services/app_shortcuts.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

class ShortcutsSettingsTab extends StatelessWidget {
  const ShortcutsSettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ShortcutGroup(
            title: l10n.shortcutsGeneralGroup,
            entries: [
              for (final shortcut in AppShortcut.values)
                _ShortcutEntry(
                  label: shortcut.label(l10n),
                  keys: ['⌘', '⌥', shortcut.keyLabel],
                ),
            ],
          ),
          const SizedBox(height: 24),
          _ShortcutGroup(
            title: l10n.shortcutsPageGroup,
            entries: [
              _ShortcutEntry(
                label: l10n.shortcutInsertReference,
                keys: const ['[['],
              ),
              _ShortcutEntry(label: l10n.shortcutBold, keys: const ['⌘', 'B']),
              _ShortcutEntry(label: l10n.shortcutItalic, keys: const ['⌘', 'I']),
              _ShortcutEntry(
                label: l10n.shortcutUnderline,
                keys: const ['⌘', 'U'],
              ),
              _ShortcutEntry(
                label: l10n.shortcutStrikethrough,
                keys: const ['⌘', '⇧', 'S'],
              ),
              _ShortcutEntry(label: l10n.shortcutUndo, keys: const ['⌘', 'Z']),
              _ShortcutEntry(
                label: l10n.shortcutRedo,
                keys: const ['⌘', '⇧', 'Z'],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShortcutEntry {
  const _ShortcutEntry({required this.label, required this.keys});

  final String label;

  final List<String> keys;
}

class _ShortcutGroup extends StatelessWidget {
  const _ShortcutGroup({required this.title, required this.entries});

  final String title;

  final List<_ShortcutEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.foreground,
          ),
        ),
        const SizedBox(height: 8),
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.label,
                    style: TextStyle(
                      fontSize: 14,
                      color: theme.colorScheme.foreground,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _ShortcutKeys(keys: entry.keys),
              ],
            ),
          ),
      ],
    );
  }
}

class _ShortcutKeys extends StatelessWidget {
  const _ShortcutKeys({required this.keys});

  final List<String> keys;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          _KeyCap(label: keys[i]),
        ],
      ],
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.label});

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
