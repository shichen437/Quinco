import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/api/system.dart' as system_api;
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/storage_info.dart';
import 'package:quinco/src/services/update_service.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:quinco/src/state/settings_controller.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

import 'settings_general_tab.dart';
import 'settings_shortcuts_tab.dart';
import 'settings_storage_tab.dart';
import 'settings_data_tab.dart';

Future<void> showSettingsDialog(
  BuildContext context,
  SettingsController controller, {
  Future<StorageInfo> Function() storageLoader = loadStorageInfo,
  AppController? app,
  ValueListenable<int>? closeToken,
  VoidCallback? onRestored,
}) {
  final completer = showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => SettingsDialog(
      controller: controller,
      storageLoader: storageLoader,
      app: app,
      closeToken: closeToken,
      onRestored: onRestored,
    ),
  );
  return completer.future.then((_) {});
}

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.controller,
    this.storageLoader = loadStorageInfo,
    this.app,
    this.closeToken,
    this.onRestored,
  });

  final SettingsController controller;

  final Future<StorageInfo> Function() storageLoader;

  final AppController? app;

  final ValueListenable<int>? closeToken;

  final VoidCallback? onRestored;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  _SettingsTab _tab = _SettingsTab.general;

  int _lastCloseToken = 0;

  @override
  void initState() {
    super.initState();
    final closeToken = widget.closeToken;
    if (closeToken != null) {
      _lastCloseToken = closeToken.value;
      closeToken.addListener(_onCloseToken);
    }
  }

  @override
  void dispose() {
    widget.closeToken?.removeListener(_onCloseToken);
    super.dispose();
  }

  void _onCloseToken() {
    final closeToken = widget.closeToken;
    if (closeToken == null || closeToken.value == _lastCloseToken) return;
    _lastCloseToken = closeToken.value;
    if (!mounted) return;
    closeOverlay(context);
  }

  void _selectTab(_SettingsTab tab) {
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 780,
      height: 540,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusLg),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 40,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildSidebar(theme, AppLocalizations.of(context)),
          Container(width: 1, color: theme.colorScheme.border),
          Expanded(child: _buildContent(theme, AppLocalizations.of(context))),
        ],
      ),
    );
  }

  Widget _buildSidebar(ThemeData theme, AppLocalizations l10n) {
    return Container(
      width: 200,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 2, bottom: 8),
            child: Text(l10n.settings).textSmall().muted(),
          ),
          for (final tab in _SettingsTab.values)
            _TabRow(
              tab: tab,
              selected: tab == _tab,
              onTap: () => _selectTab(tab),
            ),
        ],
      ),
    );
  }

  Widget _buildContent(ThemeData theme, AppLocalizations l10n) {
    final tab = _tab;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 16, 18),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _tabTitle(tab, l10n),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _CloseButton(),
            ],
          ),
        ),
        Container(height: 1, color: theme.colorScheme.border),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: switch (tab) {
              _SettingsTab.general => GeneralSettingsTab(
                controller: widget.controller,
              ),
              _SettingsTab.shortcuts => const ShortcutsSettingsTab(),
              _SettingsTab.storage => StorageSettingsTab(
                storageLoader: widget.storageLoader,
                app: widget.app,
              ),
              _SettingsTab.data => DataSettingsTab(
                controller: widget.controller,
                app: widget.app,
                onRestored: widget.onRestored,
              ),
              _SettingsTab.about => const _AboutTab(),
            },
          ),
        ),
      ],
    );
  }

}

class _AboutTab extends StatefulWidget {
  const _AboutTab();

  @override
  State<_AboutTab> createState() => _AboutTabState();
}

enum _UpdateCheckState { idle, checking, upToDate, hasUpdate }

class _AboutTabState extends State<_AboutTab> {
  final UpdateService _updateService = UpdateService();

  String? _currentVersion;

  _UpdateCheckState _checkState = _UpdateCheckState.idle;
  String? _latestVersion;

  @override
  void initState() {
    super.initState();
    _loadCurrentVersion();
  }

  Future<void> _loadCurrentVersion() async {
    String version;
    try {
      version = await system_api.appVersion();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _currentVersion = UpdateService.normalizeVersion(version);
    });
  }

  @override
  void dispose() {
    _updateService.close();
    super.dispose();
  }

  Future<void> _checkForUpdate() async {
    final current = _currentVersion;
    setState(() {
      _checkState = _UpdateCheckState.checking;
      _latestVersion = null;
    });
    final latest = await _updateService.fetchLatestVersion();
    if (!mounted) return;
    setState(() {
      if (latest == null || (current != null && latest == current)) {
        _checkState = _UpdateCheckState.upToDate;
        _latestVersion = null;
      } else {
        _checkState = _UpdateCheckState.hasUpdate;
        _latestVersion = latest;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(
      fontSize: 13,
      color: theme.colorScheme.mutedForeground,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Quinco',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_currentVersion ?? '—', style: muted),
                    const SizedBox(width: 8),
                    _CheckUpdateButton(
                      label: AppLocalizations.of(context).checkUpdate,
                      enabled: _checkState != _UpdateCheckState.checking,
                      onTap: _checkForUpdate,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SizedBox(height: 18, child: Center(child: _buildCheckResult())),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.of(context).appDescription,
                  style: muted,
                ),
                const SizedBox(height: 40),
                _FeedbackLine(
                  url: 'https://github.com/shichen437/Quinco',
                  style: muted,
                ),
              ],
            ),
          ),
        ),
        Center(
          child: Text(
            '© ${DateTime.now().year} shichen437',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.mutedForeground,
            ),
          ),
        ),
      ],
    );
  }

  Widget? _buildCheckResult() {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final style = TextStyle(
      fontSize: 12,
      color: theme.colorScheme.mutedForeground,
    );
    switch (_checkState) {
      case _UpdateCheckState.idle:
        return null;
      case _UpdateCheckState.checking:
        return Text(l10n.checkingUpdate, style: style);
      case _UpdateCheckState.upToDate:
        return Text(l10n.upToDate, style: style);
      case _UpdateCheckState.hasUpdate:
        final version = _latestVersion;
        if (version == null) return null;
        return Text(
          version,
          style: style.copyWith(color: theme.colorScheme.primary),
        );
    }
  }
}

class _CheckUpdateButton extends StatelessWidget {
  const _CheckUpdateButton({
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.mutedForeground.withValues(
      alpha: enabled ? 1 : 0.5,
    );
    return Clickable(
      onPressed: enabled ? onTap : null,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (!enabled) return null;
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.refresh_cw, size: 12, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
      ),
    );
  }
}

Future<void> _launchExternal(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    log.warn('打开链接失败', error: e, tag: 'Settings');
  }
}

class _FeedbackLine extends StatefulWidget {
  const _FeedbackLine({required this.url, required this.style});

  final String url;
  final TextStyle style;

  @override
  State<_FeedbackLine> createState() => _FeedbackLineState();
}

class _FeedbackLineState extends State<_FeedbackLine> {
  late final TapGestureRecognizer _repoLink;

  @override
  void initState() {
    super.initState();
    _repoLink = TapGestureRecognizer()
      ..onTap = () => _launchExternal(widget.url);
  }

  @override
  void dispose() {
    _repoLink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkStyle = widget.style.copyWith(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
    );
    final l10n = AppLocalizations.of(context);
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          TextSpan(text: l10n.feedbackBeforeLink),
          TextSpan(text: 'Github', style: linkStyle, recognizer: _repoLink),
          TextSpan(text: l10n.feedbackMiddle),
          TextSpan(
            text: l10n.feedbackShare,
            style: linkStyle,
            recognizer: _repoLink,
          ),
          TextSpan(text: l10n.feedbackAfter),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

String _tabTitle(_SettingsTab tab, AppLocalizations l10n) => switch (tab) {
  _SettingsTab.general => l10n.general,
  _SettingsTab.shortcuts => l10n.shortcuts,
  _SettingsTab.storage => l10n.storage,
  _SettingsTab.data => l10n.data,
  _SettingsTab.about => l10n.about,
};

enum _SettingsTab {
  general(LucideIcons.settings_2),
  shortcuts(LucideIcons.keyboard),
  storage(LucideIcons.hard_drive),
  data(LucideIcons.database),
  about(LucideIcons.info);

  const _SettingsTab(this.icon);

  final IconData icon;
}

class _TabRow extends StatelessWidget {
  const _TabRow({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _SettingsTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Clickable(
        onPressed: onTap,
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(
                tab.icon,
                size: 16,
                color: selected
                    ? theme.colorScheme.foreground
                    : theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 10),
              Text(
                _tabTitle(tab, l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: selected
                      ? theme.colorScheme.foreground
                      : theme.colorScheme.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: () => closeOverlay(context),
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: SizedBox(
        width: 28,
        height: 28,
        child: Center(
          child: Icon(
            LucideIcons.x,
            size: 16,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}
