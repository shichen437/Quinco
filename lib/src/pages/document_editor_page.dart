import 'dart:async';

import 'package:flutter/gestures.dart' show TapDragUpDetails;
import 'package:flutter/material.dart' show SelectionArea;
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/widgets/backlinks.dart';
import 'package:quinco/src/widgets/block_handles.dart';
import 'package:quinco/src/widgets/collapsible_section.dart';
import 'package:quinco/src/widgets/document_editor.dart';
import 'package:quinco/src/widgets/document_metadata.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

const double _contentMaxWidth = 720;

class DocumentEditorPage extends StatefulWidget {
  const DocumentEditorPage({
    super.key,
    required this.document,
    required this.onTitleChanged,
    this.onOpenDocument,
    this.repository,
  });

  final Document document;

  final ValueChanged<String> onTitleChanged;

  final void Function(String docId)? onOpenDocument;

  final DocumentRepository? repository;

  @override
  State<DocumentEditorPage> createState() => _DocumentEditorPageState();
}

class _DocumentEditorPageState extends State<DocumentEditorPage>
    implements TextSelectionGestureDetectorBuilderDelegate {
  late final TextEditingController _titleController;
  final FocusNode _titleFocus = FocusNode();

  final GlobalKey<EditableTextState> _titleEditableKey =
      GlobalKey<EditableTextState>();

  bool get _titleEditable => !widget.document.isLock;

  late final _TitleGestureBuilder _titleGestures = _TitleGestureBuilder(
    delegate: this,
  );

  Timer? _saveTimer;

  String? _savedTitle;

  late final DocumentRepository _repository =
      widget.repository ?? Repositories.frb.document;

  @override
  void initState() {
    super.initState();
    _savedTitle = widget.document.title;
    _titleController = TextEditingController(text: _savedTitle ?? '');
  }

  @override
  void didUpdateWidget(covariant DocumentEditorPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.id != widget.document.id) {
      unawaited(_flushTitle(docId: oldWidget.document.id));
      _savedTitle = widget.document.title;
      _titleController.text = _savedTitle ?? '';
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    unawaited(_flushTitle(docId: widget.document.id));
    _titleController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  Future<void> _flushTitle({required String docId}) async {
    final text = _titleController.text;
    if (text == (_savedTitle ?? '')) return;
    try {
      await _repository.setTitle(
        id: docId,
        title: text.isEmpty ? null : text,
      );
      _savedTitle = text.isEmpty ? null : text;
    } catch (e, st) {
      log.error('保存标题', tag: 'DocumentEditorPage', error: e, stackTrace: st);
    }
  }

  void _onTitleChanged(String value) {
    widget.onTitleChanged(value);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _saveTitleNow);
  }

  Future<void> _saveTitleNow() async {
    await _flushTitle(docId: widget.document.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        width: _contentMaxWidth + kBlockGutterWidth,
        padding: const EdgeInsets.only(top: 24, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: kBlockGutterWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTitle(context),
                  if (widget.document.isLock) _buildLockedBanner(context),
                  CollapsibleSection(
                    title: l10n.metadata,
                    titlePadding: const EdgeInsets.symmetric(vertical: 6),
                    contentPadding: const EdgeInsets.only(left: 20, bottom: 8),
                    contentBuilder: (context) => DocumentMetadataSection(
                      document: widget.document,
                      readOnly: widget.document.isLock,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: DocumentEditor(
                docId: widget.document.id,
                onOpenDocument: widget.onOpenDocument,
                readOnly: widget.document.isLock,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: kBlockGutterWidth),
              child: CollapsibleSection(
                title: l10n.backlinks,
                titlePadding: const EdgeInsets.symmetric(vertical: 6),
                contentPadding: const EdgeInsets.only(left: 20, bottom: 8),
                contentBuilder: (context) =>
                    BacklinksSection(docId: widget.document.id),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitle(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    if (!_titleEditable) {
      final text = _titleController.text;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(
          height: 38,
          child: SelectionArea(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                text.isEmpty ? l10n.untitled : text,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  color: text.isEmpty
                      ? theme.colorScheme.mutedForeground.withValues(
                          alpha: 0.4,
                        )
                      : theme.colorScheme.foreground,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _titleController,
        builder: (context, value, _) {
          return SizedBox(
            height: 38,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _titleGestures.buildGestureDetector(
                    behavior: HitTestBehavior.translucent,
                    child: EditableText(
                      key: _titleEditableKey,
                      controller: _titleController,
                      focusNode: _titleFocus,
                      rendererIgnoresPointer: true,
                      mouseCursor: SystemMouseCursors.text,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: theme.colorScheme.foreground,
                      ),
                      cursorColor: theme.colorScheme.primary,
                      backgroundCursorColor: theme.colorScheme.mutedForeground,
                      selectionColor: theme.colorScheme.primary.withValues(
                        alpha: 0.25,
                      ),
                      maxLines: 1,
                      onChanged: _onTitleChanged,
                    ),
                  ),
                ),
                if (value.text.isEmpty)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      l10n.untitled,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: theme.colorScheme.mutedForeground.withValues(
                          alpha: 0.4,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLockedBanner(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Row(
        children: [
          Icon(
            LucideIcons.lock,
            size: 13,
            color: theme.colorScheme.mutedForeground.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 6),
          Text(
            AppLocalizations.of(context).lockedBanner,
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.mutedForeground.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  @override
  GlobalKey<EditableTextState> get editableTextKey => _titleEditableKey;

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;
}

class _TitleGestureBuilder extends TextSelectionGestureDetectorBuilder {
  _TitleGestureBuilder({required super.delegate});

  @override
  void onSingleTapUp(TapDragUpDetails details) {
    super.onSingleTapUp(details);
    editableText.requestKeyboard();
  }
}
