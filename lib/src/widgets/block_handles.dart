import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

const double kBlockGutterWidth = 44.0;

const double _handleButtonSize = 20.0;

class BlockHandles extends StatefulWidget {
  const BlockHandles({
    super.key,
    required this.node,
    required this.editorState,
    required this.child,
    this.focusNode,
    this.readOnly = false,
    this.onHoverChanged,
  });

  final Node node;
  final EditorState editorState;

  final Widget child;

  final FocusNode? focusNode;

  final bool readOnly;

  final ValueChanged<bool>? onHoverChanged;

  @override
  State<BlockHandles> createState() => _BlockHandlesState();
}

enum _DropPosition { none, before, after }

class _BlockHandlesState extends State<BlockHandles> {
  bool _hovered = false;

  bool _dragging = false;

  _DropPosition _dropPosition = _DropPosition.none;

  bool get _showHandles => !widget.readOnly && (_hovered || _dragging);

  void _setHovered(bool value) {
    if (_hovered != value) {
      setState(() => _hovered = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DragTarget<Node>(
      onWillAcceptWithDetails: (details) =>
          !widget.readOnly && details.data.path != widget.node.path,
      onMove: _onDragMove,
      onLeave: (_) => _updateDropPosition(_DropPosition.none),
      onAcceptWithDetails: _onDragAccept,
      builder: (context, _, _) {
        return MouseRegion(
          onEnter: (_) {
            _setHovered(true);
            widget.onHoverChanged?.call(true);
          },
          onExit: (_) {
            _setHovered(false);
            widget.onHoverChanged?.call(false);
          },
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: kBlockGutterWidth,
                    child: Center(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 120),
                        opacity: _showHandles ? 1.0 : 0.0,
                        child: IgnorePointer(
                          ignoring: !_showHandles,
                          child: _buildHandles(context),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: widget.child),
                ],
              ),
              if (_dropPosition != _DropPosition.none)
                Positioned(
                  left: kBlockGutterWidth,
                  right: 0,
                  top: _dropPosition == _DropPosition.before ? -1.0 : null,
                  bottom: _dropPosition == _DropPosition.after ? -1.0 : null,
                  child: Container(height: 2.0, color: colorScheme.primary),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHandles(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _HandleButton(
          icon: LucideIcons.plus,
          onPressed: _insertParagraphAfter,
        ),
        const SizedBox(width: 4.0),
        _DragHandle(
          node: widget.node,
          onPressed: _selectBlock,
          onDraggingChanged: (dragging) => setState(() => _dragging = dragging),
        ),
      ],
    );
  }

  Future<void> _selectBlock() async {
    final editorState = widget.editorState;
    final path = widget.node.path;
    final selection = Selection(
      start: Position(path: path, offset: 0),
      end: Position(path: path, offset: widget.node.delta?.length ?? 0),
    );
    await editorState.updateSelectionWithReason(
      selection,
      reason: SelectionUpdateReason.uiEvent,
      customSelectionType: SelectionType.block,
    );
    widget.focusNode?.requestFocus();
  }

  Future<void> _insertParagraphAfter() async {
    final editorState = widget.editorState;
    final path = widget.node.path;
    final transaction = editorState.transaction;
    transaction.insertNode(path.next, paragraphNode());
    transaction.afterSelection = Selection.collapsed(
      Position(path: path.next, offset: 0),
    );
    await editorState.apply(transaction);
  }

  void _onDragMove(DragTargetDetails<Node> details) {
    final box = context.findRenderObject();
    if (box is RenderBox && box.attached) {
      final local = box.globalToLocal(details.offset);
      _updateDropPosition(
        local.dy < box.size.height / 2
            ? _DropPosition.before
            : _DropPosition.after,
      );
    }
    _autoScroll(details.offset);
  }

  void _onDragAccept(DragTargetDetails<Node> details) {
    final position = _dropPosition;
    _updateDropPosition(_DropPosition.none);
    if (position == _DropPosition.none) {
      return;
    }
    final targetPath = position == _DropPosition.before
        ? widget.node.path
        : widget.node.path.next;
    final transaction = widget.editorState.transaction;
    transaction.moveNode(targetPath, details.data);
    widget.editorState.apply(transaction);
  }

  void _updateDropPosition(_DropPosition position) {
    if (_dropPosition != position) {
      setState(() => _dropPosition = position);
    }
  }

  void _autoScroll(Offset globalPosition) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    final box = scrollable.context.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final position = scrollable.position;
    final local = box.globalToLocal(globalPosition);
    const edge = 56.0;
    if (local.dy < edge && position.pixels > position.minScrollExtent) {
      final delta = (edge - local.dy) / edge * 14.0;
      position.jumpTo(
        (position.pixels - delta).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    } else if (local.dy > box.size.height - edge &&
        position.pixels < position.maxScrollExtent) {
      final delta = (local.dy - (box.size.height - edge)) / edge * 14.0;
      position.jumpTo(
        (position.pixels + delta).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
  }
}

class _HandleButton extends StatelessWidget {
  const _HandleButton({required this.icon, this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onPressed,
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
        width: _handleButtonSize,
        height: _handleButtonSize,
        child: Center(
          child: Icon(
            icon,
            size: 15.0,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _DragHandle extends StatelessWidget {
  const _DragHandle({
    required this.node,
    required this.onPressed,
    required this.onDraggingChanged,
  });

  final Node node;

  final VoidCallback onPressed;

  final ValueChanged<bool> onDraggingChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Draggable<Node>(
      data: node,
      dragAnchorStrategy: (_, _, _) => Offset.zero,
      onDragStarted: () => onDraggingChanged(true),
      onDragEnd: (_) => onDraggingChanged(false),
      onDraggableCanceled: (_, _) => onDraggingChanged(false),
      feedback: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.popover,
          borderRadius: BorderRadius.circular(theme.radiusSm),
          boxShadow: [
            const BoxShadow(
              color: Color(0x66000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          LucideIcons.grip_vertical,
          size: 15.0,
          color: theme.colorScheme.mutedForeground,
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.4,
        child: _HandleButton(
          icon: LucideIcons.grip_vertical,
          onPressed: onPressed,
        ),
      ),
      child: _HandleButton(
        icon: LucideIcons.grip_vertical,
        onPressed: onPressed,
      ),
    );
  }
}
