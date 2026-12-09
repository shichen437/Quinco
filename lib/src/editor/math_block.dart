import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart' hide TextField, Theme;
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:provider/provider.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class MathBlockKeys {
  const MathBlockKeys._();

  static const String type = 'math_equation';

  static const String tex = 'tex';
}

Node mathEquationNode({String? tex}) => Node(
      type: MathBlockKeys.type,
      attributes: {MathBlockKeys.tex: tex ?? ''},
    );

class MathBlockComponentBuilder extends BlockComponentBuilder {
  @override
  BlockComponentWidget build(BlockComponentContext blockComponentContext) {
    final node = blockComponentContext.node;
    return MathBlockComponentWidget(
      key: node.key,
      node: node,
      configuration: configuration,
      showActions: showActions(node),
      actionBuilder: (context, state) =>
          actionBuilder(blockComponentContext, state),
      actionTrailingBuilder: (context, state) =>
          actionTrailingBuilder(blockComponentContext, state),
    );
  }

  @override
  BlockComponentValidate get validate => (node) => node.children.isEmpty;
}

class MathBlockComponentWidget extends BlockComponentStatefulWidget {
  const MathBlockComponentWidget({
    super.key,
    required super.node,
    super.showActions,
    super.actionBuilder,
    super.actionTrailingBuilder,
    super.configuration = const BlockComponentConfiguration(),
  });

  @override
  State<MathBlockComponentWidget> createState() =>
      _MathBlockComponentWidgetState();
}

class _MathBlockComponentWidgetState extends State<MathBlockComponentWidget>
    with SelectableMixin, BlockComponentConfigurable {
  @override
  BlockComponentConfiguration get configuration => widget.configuration;

  @override
  Node get node => widget.node;

  final GlobalKey _blockKey = GlobalKey();
  final FocusNode _focusNode = FocusNode();
  late final FrameSafeTextEditingController _controller;

  bool _editing = false;
  bool _hovered = false;

  late EditorState editorState;

  String get _tex => node.attributes[MathBlockKeys.tex] as String? ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    editorState = context.read<EditorState>();
  }

  @override
  void initState() {
    super.initState();
    _controller = FrameSafeTextEditingController(text: _tex);
    _controller.addListener(_onSourceChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onSourceChanged);
    _controller.dispose();
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onSourceChanged() {
    final value = _controller.text;
    if (value == _tex) return;
    final transaction = editorState.transaction
      ..updateNode(node, {MathBlockKeys.tex: value});
    editorState.apply(transaction);
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus && _editing && mounted) {
      setState(() => _editing = false);
    }
  }

  void _startEditing() {
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  RenderBox? get _renderBox => context.findRenderObject() as RenderBox?;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showFrame = _editing || _hovered;
    Widget child = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        key: _blockKey,
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: theme.colorScheme.muted
              .withValues(alpha: showFrame ? 0.35 : 0.0),
          borderRadius: BorderRadius.circular(theme.radiusSm),
          border: Border.all(
            color: theme.colorScheme.border
                .withValues(alpha: showFrame ? 1.0 : 0.0),
          ),
        ),
        child: _editing ? _buildEditor(context) : _buildDisplay(context),
      ),
    );

    final state = context.read<EditorState>();
    child = BlockSelectionContainer(
      node: node,
      delegate: this,
      listenable: state.selectionNotifier,
      remoteSelection: state.remoteSelections,
      blockColor: state.editorStyle.selectionColor,
      cursorColor: state.editorStyle.cursorColor,
      selectionColor: state.editorStyle.selectionColor,
      supportTypes: const [
        BlockSelectionType.block,
        BlockSelectionType.cursor,
        BlockSelectionType.selection,
      ],
      child: child,
    );

    if (widget.showActions && widget.actionBuilder != null) {
      child = BlockComponentActionWrapper(
        node: node,
        actionBuilder: widget.actionBuilder!,
        actionTrailingBuilder: widget.actionTrailingBuilder,
        child: child,
      );
    }
    return child;
  }

  Widget _buildDisplay(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final tex = _tex;
    return Clickable(
      onPressed: _startEditing,
      enableFeedback: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: tex.isEmpty
            ? Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.square_function,
                      size: 14,
                      color: theme.colorScheme.mutedForeground,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.mathHint,
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  ],
                ),
              )
            : _buildMath(tex),
      ),
    );
  }

  Widget _buildEditor(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          focusNode: _focusNode,
          placeholder: const Text(r'a^2 + b^2 = c^2'),
          maxLines: 1,
          onSubmitted: (_) => setState(() => _editing = false),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.background,
            borderRadius: BorderRadius.circular(theme.radiusSm),
            border: Border.all(color: theme.colorScheme.border),
          ),
          child: _tex.isEmpty
              ? Text(
                  l10n.mathPreview,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.mutedForeground,
                  ),
                )
              : _buildMath(_tex),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.mathKeyboardHint,
          style: TextStyle(
            fontSize: 11,
            color: theme.colorScheme.mutedForeground.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildMath(String tex) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        final math = Math.tex(
          tex,
          mathStyle: MathStyle.display,
          textStyle: TextStyle(
            fontSize: 20,
            color: theme.colorScheme.foreground,
          ),
          onErrorFallback: (error) => Text(
            error.messageWithType,
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.destructive,
            ),
          ),
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: viewportWidth),
            child: Center(child: math),
          ),
        );
      },
    );
  }


  @override
  Position start() => Position(path: widget.node.path, offset: 0);

  @override
  Position end() => Position(path: widget.node.path, offset: 1);

  @override
  Position getPositionInOffset(Offset start) => end();

  @override
  bool get shouldCursorBlink => false;

  @override
  CursorStyle get cursorStyle => CursorStyle.cover;

  @override
  Rect getBlockRect({bool shiftWithBaseOffset = false}) {
    final rects = getRectsInSelection(Selection.invalid());
    if (rects.isNotEmpty) return rects.first;
    final box = context.findRenderObject();
    if (box is RenderBox) return Offset.zero & box.size;
    return Rect.zero;
  }

  @override
  Rect? getCursorRectInPosition(
    Position position, {
    bool shiftWithBaseOffset = false,
  }) {
    if (_renderBox == null) {
      return null;
    }
    return getRectsInSelection(
      Selection.collapsed(position),
      shiftWithBaseOffset: shiftWithBaseOffset,
    ).firstOrNull;
  }

  @override
  List<Rect> getRectsInSelection(
    Selection selection, {
    bool shiftWithBaseOffset = false,
  }) {
    if (_renderBox == null) {
      return [];
    }
    final parentBox = context.findRenderObject();
    final blockBox = _blockKey.currentContext?.findRenderObject();
    if (parentBox is RenderBox && blockBox is RenderBox) {
      return [
        (shiftWithBaseOffset
                ? blockBox.localToGlobal(Offset.zero, ancestor: parentBox)
                : Offset.zero) &
            blockBox.size,
      ];
    }
    return [Offset.zero & _renderBox!.size];
  }

  @override
  Selection getSelectionInRange(Offset start, Offset end) =>
      Selection.single(path: widget.node.path, startOffset: 0, endOffset: 1);

  @override
  Offset localToGlobal(Offset offset, {bool shiftWithBaseOffset = false}) =>
      _renderBox!.localToGlobal(offset);

  @override
  TextDirection textDirection() {
    return Directionality.maybeOf(context) ?? TextDirection.ltr;
  }
}

SelectionMenuItem mathBlockMenuItem() => SelectionMenuItem(
      getName: () =>
          (AppLocalizations.instance ?? const AppLocalizationsZh())
              .mathBlockName,
      keywords: const ['math', 'equation', 'latex', 'tex', '公式', '数学'],
      icon: (editorState, isSelected, style) => Icon(
        LucideIcons.square_function,
        size: 18.0,
        color: isSelected
            ? style.selectionMenuItemSelectedIconColor
            : style.selectionMenuItemIconColor,
      ),
      handler: (editorState, _, _) {
        insertNodeAfterSelection(editorState, mathEquationNode());
      },
    );
