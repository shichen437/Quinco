import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import 'tag_colors.dart';

const int _kMaxVisibleTags = 5;

const double _kRowHeight = 30;

void showDocumentTagPanel(
  BuildContext anchorContext, {
  required String docId,
  int? wid,
  Offset? at,
  Future<List<Tag>> Function(int? wid)? loadTags,
  Future<List<Tag>> Function(String docId)? loadDocumentTags,
  Future<Tag> Function(String docId, String name)? addTag,
  VoidCallback? onChanged,
}) {
  final clickAt = at;
  showOverlay<void>(
    anchorContext,
    PopoverConfiguration(
      anchor: ContextAnchor(anchorContext),
      alignment: clickAt == null ? Alignment.topCenter : Alignment.topLeft,
      anchorAlignment: clickAt == null ? Alignment.bottomCenter : null,
      position: clickAt == null ? null : clickAt + const Offset(0, 4),
      offset: clickAt == null ? const Offset(0, 4) : null,
      follow: clickAt == null,
      barrierDismissable: true,
    ),
    adaptive: false,
    builder: (context) => DocumentTagPanel(
      docId: docId,
      wid: wid,
      loadTags: loadTags,
      loadDocumentTags: loadDocumentTags,
      addTag: addTag,
      onChanged: onChanged,
    ),
  );
}

class DocumentTagPanel extends StatefulWidget {
  const DocumentTagPanel({
    super.key,
    required this.docId,
    this.wid,
    this.loadTags,
    this.loadDocumentTags,
    this.addTag,
    this.onChanged,
  });

  final String docId;

  final int? wid;

  final Future<List<Tag>> Function(int? wid)? loadTags;

  final Future<List<Tag>> Function(String docId)? loadDocumentTags;

  final Future<Tag> Function(String docId, String name)? addTag;

  final VoidCallback? onChanged;

  @override
  State<DocumentTagPanel> createState() => _DocumentTagPanelState();
}

class _DocumentTagPanelState extends State<DocumentTagPanel> {
  final FrameSafeTextEditingController _controller =
      FrameSafeTextEditingController();

  List<Tag>? _all;

  Set<int> _linkedIds = const {};

  String _query = '';
  bool _loading = false;
  bool _submitting = false;

  String? _loadError;

  String? _actionError;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onQueryChanged);
    _load();
  }

  @override
  void dispose() {
    _controller.removeListener(_onQueryChanged);
    _controller.dispose();
    super.dispose();
  }

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final all = await (widget.loadTags ??
          (int? wid) => Repositories.frb.tag.list(wid: wid))(widget.wid);
      final linked = await (widget.loadDocumentTags ??
          (String id) => Repositories.frb.document.tags(id))(widget.docId);
      if (!mounted) return;
      setState(() {
        _all = all;
        _linkedIds = {for (final tag in linked) tag.id};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = _l10n.loadFailed(describeError(e, _l10n));
        _loading = false;
      });
    }
  }

  void _onQueryChanged() {
    setState(() => _query = _controller.text);
  }

  String get _keyword => _query.trim();

  List<Tag> get _visible {
    final all = _all;
    if (all == null) return const [];
    final keyword = _keyword.toLowerCase();
    final matched = all
        .where((tag) => !_linkedIds.contains(tag.id))
        .where(
          (tag) => keyword.isEmpty || tag.name.toLowerCase().contains(keyword),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return matched.take(_kMaxVisibleTags).toList();
  }

  bool get _canCreate {
    final keyword = _keyword;
    final all = _all;
    if (keyword.isEmpty || all == null) return false;
    return !all.any((tag) => tag.name == keyword);
  }

  Future<void> _apply(String name) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _actionError = null;
    });
    try {
      await (widget.addTag ?? _defaultAdd)(widget.docId, name);
      if (!mounted) return;
      widget.onChanged?.call();
      closeOverlay(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _actionError = _l10n.associateFailed(describeError(e, _l10n));
      });
    }
  }

  Future<Tag> _defaultAdd(String docId, String name) =>
      Repositories.frb.document.addTag(id: docId, name: name);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const ValueKey('document-tag-panel'),
      width: 260,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
              controller: _controller,
              placeholder: Text(l10n.searchOrCreateTag),
              autofocus: true,
              enabled: !_submitting,
            ),
          ),
          const SizedBox(height: 4),
          _buildList(theme, l10n),
          if (_canCreate) ...[
            const Divider(height: 12),
            _TagRow(
              icon: Icon(
                LucideIcons.plus,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
              label: l10n.createTagWith(_keyword),
              onTap: () => _apply(_keyword),
            ),
          ],
          if (_actionError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
              child: Text(
                _actionError!,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.destructive,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildList(ThemeData theme, AppLocalizations l10n) {
    if (_loading) {
      return _buildPlaceholder(theme, l10n.loading);
    }
    if (_loadError != null) {
      return _buildPlaceholder(theme, _loadError!, destructive: true);
    }
    final visible = _visible;
    if (visible.isEmpty) {
      return _buildPlaceholder(
        theme,
        _keyword.isEmpty ? l10n.noAddableTags : l10n.noMatchTags,
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _kMaxVisibleTags * _kRowHeight),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final tag in visible)
              _TagRow(
                dotColor:
                    parseHexColor(tag.color) ?? theme.colorScheme.primary,
                label: tag.name,
                onTap: () => _apply(tag.name),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder(ThemeData theme, String text, {bool destructive = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          color: destructive
              ? theme.colorScheme.destructive
              : theme.colorScheme.mutedForeground,
        ),
      ),
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({required this.label, required this.onTap, this.dotColor, this.icon});

  final String label;
  final VoidCallback onTap;

  final Color? dotColor;

  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onTap,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: SizedBox(
        height: _kRowHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              if (dotColor != null)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                )
              else if (icon != null)
                SizedBox(width: 14, height: 14, child: Center(child: icon)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
