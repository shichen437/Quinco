import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

Future<void> showSearchPanel(
  BuildContext context, {
  required int? wid,
  required Future<void> Function() onCreateDocument,
  required VoidCallback onOpenTrash,
  required Future<void> Function(Document document) onOpenDocument,
  ValueListenable<int>? closeToken,
}) {
  final completer = showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => SearchPanel(
      wid: wid,
      onCreateDocument: onCreateDocument,
      onOpenTrash: onOpenTrash,
      onOpenDocument: onOpenDocument,
      closeToken: closeToken,
    ),
  );
  return completer.future.then((_) {});
}

class SearchPanel extends StatefulWidget {
  const SearchPanel({
    super.key,
    required this.wid,
    required this.onCreateDocument,
    required this.onOpenTrash,
    required this.onOpenDocument,
    this.closeToken,
  });

  final int? wid;

  final Future<void> Function() onCreateDocument;

  final VoidCallback onOpenTrash;

  final Future<void> Function(Document document) onOpenDocument;

  final ValueListenable<int>? closeToken;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> {
  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  static const int _maxResults = 8;

  static const double _rowHeight = 40;

  static const Duration _debounceDelay = Duration(milliseconds: 250);

  final FrameSafeTextEditingController _controller =
      FrameSafeTextEditingController();
  Timer? _debounceTimer;

  List<Document> _results = const [];
  String _query = '';
  bool _loading = false;
  String? _error;

  int _requestSeq = 0;

  int _lastCloseToken = 0;

  @override
  void initState() {
    super.initState();
    final closeToken = widget.closeToken;
    if (closeToken != null) {
      _lastCloseToken = closeToken.value;
      closeToken.addListener(_onCloseToken);
    }
    _controller.addListener(_onQueryChanged);
    _runSearch();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    widget.closeToken?.removeListener(_onCloseToken);
    _controller.removeListener(_onQueryChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onCloseToken() {
    final closeToken = widget.closeToken;
    if (closeToken == null || closeToken.value == _lastCloseToken) return;
    _lastCloseToken = closeToken.value;
    if (!mounted) return;
    closeOverlay(context);
  }

  Future<void> _runSearch() async {
    final wid = widget.wid;
    if (wid == null) {
      setState(() => _error = _l10n.errorNoWorkspace);
      return;
    }
    final seq = ++_requestSeq;
    setState(() => _loading = true);
    try {
      final results = await Repositories.frb.document.search(
        wid: wid,
        query: _query,
        limit: _maxResults,
      );
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _results = results;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _error = _l10n.loadFailed(describeError(e, _l10n));
        _loading = false;
      });
    }
  }

  void _onQueryChanged() {
    setState(() => _query = _controller.text);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, _runSearch);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 520,
      padding: const EdgeInsets.all(12),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSearchField(l10n),
          const SizedBox(height: 8),
          _buildResults(theme, l10n),
          if (_results.length < _maxResults && !_loading && _error == null) ...[
            _CommandRow(
              label: l10n.newDocument,
              onTap: () {
                closeOverlay(context);
                widget.onCreateDocument();
              },
            ),
            _CommandRow(
              label: l10n.trash,
              onTap: () {
                closeOverlay(context);
                widget.onOpenTrash();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchField(AppLocalizations l10n) {
    return TextField(
      controller: _controller,
      placeholder: Text(l10n.searchDocuments),
      autofocus: true,
    );
  }

  Widget _buildResults(ThemeData theme, AppLocalizations l10n) {
    if (_loading) {
      return _buildPlaceholder(theme, l10n.searching);
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          _error!,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.destructive),
        ),
      );
    }
    final results = _results;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _maxResults * _rowHeight),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final document in results)
              _ResultRow(
                document: document,
                onTap: () {
                  closeOverlay(context);
                  widget.onOpenDocument(document);
                },
              ),
            if (results.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _query.trim().isEmpty
                      ? l10n.noDocuments
                      : l10n.noMatchDocuments,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder(ThemeData theme, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          color: theme.colorScheme.mutedForeground,
        ),
      ),
    );
  }
}

class _ResultRow extends StatefulWidget {
  const _ResultRow({required this.document, required this.onTap});

  final Document document;
  final VoidCallback onTap;

  @override
  State<_ResultRow> createState() => _ResultRowState();
}

class _ResultRowState extends State<_ResultRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final document = widget.document;
    final l10n = AppLocalizations.of(context);
    final title =
        (document.title?.isEmpty ?? true) ? l10n.untitled : document.title!;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: _hovering
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  l10n.documents,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommandRow extends StatefulWidget {
  const _CommandRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_CommandRow> createState() => _CommandRowState();
}

class _CommandRowState extends State<_CommandRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: _hovering
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  AppLocalizations.of(context).commands,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
