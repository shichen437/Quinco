import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/editor/code_block.dart';
import 'package:quinco/src/editor/editor_overlay_panel.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

const double _panelWidth = 300.0;

const double _panelMaxHeight = 560.0;

const double _rowHeight = 34.0;

enum CodeBlockPanelKind { language, theme }

EditorOverlayPanelHandle? showCodeBlockLanguagePanel({
  required BuildContext context,
  required Rect anchor,
  required String currentLanguage,
  required ValueChanged<String> onSelectLanguage,
}) {
  return showEditorOverlayPanel(
    context: context,
    position: Offset(anchor.right - _panelWidth, anchor.bottom + 6),
    anchorTopY: anchor.top,
    width: _panelWidth,
    maxHeight: _panelMaxHeight,
    panelBuilder: (close) => CodeBlockPanel(
      kind: CodeBlockPanelKind.language,
      currentLanguage: currentLanguage,
      onSelectLanguage: onSelectLanguage,
      onClose: close,
    ),
  );
}

EditorOverlayPanelHandle? showCodeBlockThemePanel({
  required BuildContext context,
  required Rect anchor,
  required String currentTheme,
  required ValueChanged<String> onSelectTheme,
}) {
  return showEditorOverlayPanel(
    context: context,
    position: Offset(anchor.right - _panelWidth, anchor.bottom + 6),
    anchorTopY: anchor.top,
    width: _panelWidth,
    maxHeight: _panelMaxHeight,
    panelBuilder: (close) => CodeBlockPanel(
      kind: CodeBlockPanelKind.theme,
      currentTheme: currentTheme,
      onSelectTheme: onSelectTheme,
      onClose: close,
    ),
  );
}

class CodeBlockPanel extends StatefulWidget {
  const CodeBlockPanel({
    super.key,
    required this.kind,
    this.currentLanguage = kDefaultCodeLanguage,
    this.onSelectLanguage,
    this.currentTheme = kDefaultCodeTheme,
    this.onSelectTheme,
    required this.onClose,
  });

  final CodeBlockPanelKind kind;
  final String currentLanguage;
  final ValueChanged<String>? onSelectLanguage;
  final String currentTheme;
  final ValueChanged<String>? onSelectTheme;
  final VoidCallback onClose;

  @override
  State<CodeBlockPanel> createState() => _CodeBlockPanelState();
}

class _CodeBlockPanelState extends EditorPanelState<CodeBlockPanel> {
  @override
  VoidCallback? get onClosePanel => widget.onClose;

  late final FrameSafeTextEditingController _searchController;
  late final FocusNode _searchFocus;

  String _query = '';

  bool get _isLanguage => widget.kind == CodeBlockPanelKind.language;

  @override
  void initState() {
    super.initState();
    _searchController = FrameSafeTextEditingController();
    _searchFocus = FocusNode();
    if (_isLanguage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<String> get _languages {
    var languages = kCodeLanguages;
    if (!languages.contains(widget.currentLanguage)) {
      languages = [widget.currentLanguage, ...languages];
    }
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return languages;
    return languages
        .where((language) => language.toLowerCase().contains(query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      constraints: const BoxConstraints(maxHeight: _panelMaxHeight),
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
      child: _isLanguage
          ? _buildLanguagePanel(theme.colorScheme, l10n)
          : _buildThemePanel(theme.colorScheme, l10n),
    );
  }

  Widget _buildLanguagePanel(ColorScheme scheme, AppLocalizations l10n) {
    final languages = _languages;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocus,
            placeholder: Text(l10n.searchLanguage),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Flexible(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: languages.length,
            itemBuilder: (context, index) {
              final language = languages[index];
              return _PanelRow(
                label: codeLanguageLabel(l10n, language),
                selected: language == widget.currentLanguage,
                onPressed: () {
                  widget.onSelectLanguage?.call(language);
                  widget.onClose();
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildThemePanel(ColorScheme scheme, AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Text(
            l10n.colorTheme,
            style: TextStyle(
              fontSize: 12,
              color: scheme.mutedForeground,
            ),
          ),
        ),
        Flexible(
          child: ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: kCodeThemes.length,
            itemBuilder: (context, index) {
              final themeName = kCodeThemes[index];
              return _PanelRow(
                label: prettyCodeThemeName(themeName),
                selected: themeName == widget.currentTheme,
                onPressed: () {
                  widget.onSelectTheme?.call(themeName);
                  widget.onClose();
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

String prettyCodeThemeName(String id) => id
    .split('-')
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

class _PanelRow extends StatelessWidget {
  const _PanelRow({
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
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: SizedBox(
        height: _rowHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.foreground,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
