import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/common/settings.dart';
import 'package:quinco/src/state/settings_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

class GeneralSettingsTab extends StatelessWidget {
  const GeneralSettingsTab({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = controller.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.theme).textSmall().semiBold(),
                  const SizedBox(height: 4),
                  Text(
                    l10n.themeDescription,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 200,
              child: _ThemeSelect(controller: controller),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.language).textSmall().semiBold(),
                  const SizedBox(height: 4),
                  Text(
                    l10n.languageDescription,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 200,
              child: _LanguageSelect(controller: controller),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeSelect extends StatelessWidget {
  const _ThemeSelect({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final l10n = controller.l10n;
        final value = controller.settings.theme;
        return Clickable(
          onPressed: () => _open(context, theme),
          decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
            final hovered = states.contains(WidgetState.hovered);
            return BoxDecoration(
              color: hovered
                  ? theme.colorScheme.accent.withValues(alpha: 0.6)
                  : theme.colorScheme.background,
              borderRadius: BorderRadius.circular(theme.radiusSm),
              border: Border.all(color: theme.colorScheme.border),
            );
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    themeLabel(l10n, value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.foreground,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  LucideIcons.chevron_down,
                  size: 14,
                  color: theme.colorScheme.mutedForeground,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _open(BuildContext context, ThemeData theme) {
    showOverlay<void>(
      context,
      PopoverConfiguration(
        alignment: Alignment.topCenter,
        offset: const Offset(0, 4),
        widthConstraint: PopoverConstraint.anchorFixedSize,
        overlayBarrier: OverlayBarrier(
          padding: const EdgeInsets.symmetric(vertical: 4),
          borderRadius: BorderRadius.circular(theme.radiusLg),
        ),
      ),
      adaptive: false,
      builder: (context) => _ThemeMenu(controller: controller),
    );
  }
}

class _ThemeMenu extends StatelessWidget {
  const _ThemeMenu({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = controller.l10n;
    final current = controller.settings.theme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final value in AppTheme.values)
            _ThemeMenuItem(
              label: themeLabel(l10n, value),
              selected: value == current,
              onPressed: () {
                controller.setTheme(value);
                closeOverlay(context);
              },
            ),
        ],
      ),
    );
  }
}

class _ThemeMenuItem extends StatelessWidget {
  const _ThemeMenuItem({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onPressed,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (selected) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 14,
              child: selected
                  ? Icon(
                      LucideIcons.check,
                      size: 13,
                      color: theme.colorScheme.foreground,
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: selected
                    ? theme.colorScheme.foreground
                    : theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageSelect extends StatelessWidget {
  const _LanguageSelect({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final l10n = controller.l10n;
        final value = controller.language;
        return Clickable(
          onPressed: () => _open(context, theme),
          decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
            final hovered = states.contains(WidgetState.hovered);
            return BoxDecoration(
              color: hovered
                  ? theme.colorScheme.accent.withValues(alpha: 0.6)
                  : theme.colorScheme.background,
              borderRadius: BorderRadius.circular(theme.radiusSm),
              border: Border.all(color: theme.colorScheme.border),
            );
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    languageLabel(l10n, value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.foreground,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  LucideIcons.chevron_down,
                  size: 14,
                  color: theme.colorScheme.mutedForeground,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _open(BuildContext context, ThemeData theme) {
    showOverlay<void>(
      context,
      PopoverConfiguration(
        alignment: Alignment.topCenter,
        offset: const Offset(0, 4),
        widthConstraint: PopoverConstraint.anchorFixedSize,
        overlayBarrier: OverlayBarrier(
          padding: const EdgeInsets.symmetric(vertical: 4),
          borderRadius: BorderRadius.circular(theme.radiusLg),
        ),
      ),
      adaptive: false,
      builder: (context) => _LanguageMenu(controller: controller),
    );
  }
}

class _LanguageMenu extends StatelessWidget {
  const _LanguageMenu({required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = controller.l10n;
    final current = controller.language;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final value in AppLanguage.values)
            _LanguageMenuItem(
              label: languageLabel(l10n, value),
              selected: value == current,
              onPressed: () {
                controller.setLanguage(value);
                closeOverlay(context);
              },
            ),
        ],
      ),
    );
  }
}

class _LanguageMenuItem extends StatelessWidget {
  const _LanguageMenuItem({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onPressed,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (selected) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 14,
              child: selected
                  ? Icon(
                      LucideIcons.check,
                      size: 13,
                      color: theme.colorScheme.foreground,
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: selected
                    ? theme.colorScheme.foreground
                    : theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String languageLabel(AppLocalizations l10n, AppLanguage language) =>
    switch (language) {
      AppLanguage.chinese => l10n.chinese,
      AppLanguage.english => l10n.english,
    };

String themeLabel(AppLocalizations l10n, AppTheme theme) => switch (theme) {
  AppTheme.system => l10n.followSystem,
  AppTheme.light => l10n.lightMode,
  AppTheme.dark => l10n.darkMode,
};
