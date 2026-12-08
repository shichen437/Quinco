import 'package:flutter/widgets.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/services/app_shortcuts.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class ShortcutsSettingsTab extends StatefulWidget {
  const ShortcutsSettingsTab({super.key});

  @override
  State<ShortcutsSettingsTab> createState() => _ShortcutsSettingsTabState();
}

class _ShortcutsSettingsTabState extends State<ShortcutsSettingsTab> {
  int _selectedGroup = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groups = <_ShortcutGroupData>[
      _ShortcutGroupData(
        title: l10n.shortcutsGeneralGroup,
        entries: [
          for (final shortcut in AppShortcut.values)
            _ShortcutEntry(
              label: shortcut.label(l10n),
              keys: ['⌘', '⌥', shortcut.keyLabel],
            ),
        ],
      ),
      _ShortcutGroupData(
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
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Tabs(
            index: _selectedGroup,
            onChanged: (index) => setState(() => _selectedGroup = index),
            children: [
              for (final group in groups) TabItem(child: Text(group.title)),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 8),
            child: _ShortcutEntries(entries: groups[_selectedGroup].entries),
          ),
        ),
      ],
    );
  }
}

class _ShortcutGroupData {
  const _ShortcutGroupData({required this.title, required this.entries});

  final String title;

  final List<_ShortcutEntry> entries;
}

class _ShortcutEntry {
  const _ShortcutEntry({required this.label, required this.keys});

  final String label;

  final List<String> keys;
}

class _ShortcutEntries extends StatelessWidget {
  const _ShortcutEntries({required this.entries});

  final List<_ShortcutEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
