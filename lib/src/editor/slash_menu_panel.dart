import 'dart:async';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/editor/editor_overlay_panel.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Divider, Expanded, Flexible, LucideIcons, Row;

const Set<String> _supportNodeTypes = {
  ParagraphBlockKeys.type,
  HeadingBlockKeys.type,
  TodoListBlockKeys.type,
  BulletedListBlockKeys.type,
  NumberedListBlockKeys.type,
  QuoteBlockKeys.type,
};

enum SlashMenuGroupKind { basic, list, embed, other }

class SlashMenuGroup {
  const SlashMenuGroup(this.kind, this.items);

  final SlashMenuGroupKind kind;
  final List<SelectionMenuItem> items;
}

class SlashMenuTrigger {
  const SlashMenuTrigger({required this.nodeId, required this.startOffset});

  final String nodeId;
  final int startOffset;
}

SelectionMenuItem? _pickByKeyword(List<SelectionMenuItem> pool, String token) {
  SelectionMenuItem? found;
  for (final item in pool) {
    if (item.keywords.any((k) => k.toLowerCase().contains(token))) {
      found = item;
      break;
    }
  }
  if (found != null) {
    pool.remove(found);
  }
  return found;
}

List<SlashMenuGroup> defaultSlashMenuGroups(List<SelectionMenuItem> items) {
  final pool = List<SelectionMenuItem>.of(items);
  SelectionMenuItem? pick(String token) => _pickByKeyword(pool, token);

  final basic = [
    pick('text'),
    pick('h1'),
    pick('h2'),
    pick('h3'),
    pick('quote'),
  ].whereType<SelectionMenuItem>().toList();
  final list = [
    pick('bulleted'),
    pick('numbered'),
    pick('todo list'),
  ].whereType<SelectionMenuItem>().toList();
  final embed = [
    pick('image'),
    pick('code block'),
    pick('math'),
  ].whereType<SelectionMenuItem>().toList();
  final other = [pick('table'), pick('divider'), ...pool]
      .whereType<SelectionMenuItem>()
      .toList();

  return [
    if (basic.isNotEmpty) SlashMenuGroup(SlashMenuGroupKind.basic, basic),
    if (list.isNotEmpty) SlashMenuGroup(SlashMenuGroupKind.list, list),
    if (embed.isNotEmpty) SlashMenuGroup(SlashMenuGroupKind.embed, embed),
    if (other.isNotEmpty) SlashMenuGroup(SlashMenuGroupKind.other, other),
  ];
}

class _SlashMenuOverlayService implements SelectionMenuService {
  _SlashMenuOverlayService({required this.style});

  @override
  final SelectionMenuStyle style;

  VoidCallback? _onDismiss;
  GlobalKey? _panelKey;

  void bind({required VoidCallback onClose, required GlobalKey panelKey}) {
    _onDismiss = onClose;
    _panelKey = panelKey;
  }

  @override
  Offset get offset => Offset.zero;

  @override
  Alignment get alignment => Alignment.topLeft;

  @override
  Future<void> show() async {}

  @override
  void dismiss() => _onDismiss?.call();

  @override
  (double?, double?, double?, double?) getPosition() {
    final renderBox = _panelKey?.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) {
      return (null, null, null, null);
    }
    final origin = renderBox.localToGlobal(Offset.zero);
    return (origin.dx, origin.dy, null, null);
  }
}

bool _isSupportedNode(Node node) {
  if (!_supportNodeTypes.contains(node.type)) {
    return false;
  }
  if (node.level > 1 && node.parent != null) {
    return _isSupportedNode(node.parent!);
  }
  return true;
}

CharacterShortcutEvent createSlashMenuShortcut({
  required List<SlashMenuGroup> Function() buildGroups,
  required SelectionMenuStyle style,
}) {
  return CharacterShortcutEvent(
    key: 'quinco.slashMenu',
    character: '/',
    handler: (editorState) async {
      var selection = editorState.selection;
      if (selection == null) {
        return false;
      }
      if (!selection.isCollapsed) {
        await editorState.deleteSelection(selection);
        selection = editorState.selection;
        if (selection == null || !selection.isCollapsed) {
          return false;
        }
      }

      final node = editorState.getNodeAtPath(selection.start.path);
      if (node == null || !_isSupportedNode(node)) {
        return false;
      }

      keepEditorFocusNotifier.increase();
      final startOffset = selection.start.offset;
      final transaction = editorState.transaction
        ..insertText(node, startOffset, '/')
        ..afterSelection = Selection.collapsed(
          Position(path: selection.start.path, offset: startOffset + 1),
        );
      await editorState.apply(transaction);

      final rects = editorState.service.selectionService.selectionRects;
      final editorBox = editorState.renderBox;
      final context = node.context;
      if (rects.isNotEmpty &&
          editorBox != null &&
          context != null &&
          context.mounted) {
        final rect = rects.first;
        final origin = editorBox.localToGlobal(Offset.zero);
        showSlashMenuPanel(
          context: context,
          editorState: editorState,
          trigger: SlashMenuTrigger(nodeId: node.id, startOffset: startOffset),
          groups: buildGroups(),
          style: style,
          position: rect.topLeft,
          anchorTopY: rect.topLeft.dy,
          bounds: origin & editorBox.size,
        );
      }

      WidgetsBinding.instance.addPostFrameCallback(
        (_) => keepEditorFocusNotifier.decrease(),
      );
      return true;
    },
  );
}

EditorOverlayPanelHandle? _activeSlashHandle;

EditorOverlayPanelHandle? showSlashMenuPanel({
  required BuildContext context,
  required EditorState editorState,
  required SlashMenuTrigger trigger,
  required List<SlashMenuGroup> groups,
  required SelectionMenuStyle style,
  required Offset position,
  double? anchorTopY,
  Rect? bounds,
}) {
  _activeSlashHandle?.close();
  final service = _SlashMenuOverlayService(style: style);
  final panelKey = GlobalKey();
  final handle = showEditorOverlayPanel(
    context: context,
    position: position,
    anchorTopY: anchorTopY,
    width: 300,
    maxHeight: 420,
    bounds: bounds,
    panelBuilder: (close) => SlashMenuPanel(
      key: panelKey,
      editorState: editorState,
      trigger: trigger,
      groups: groups,
      service: service,
      onClose: close,
    ),
  );
  service.bind(onClose: () => handle?.close(), panelKey: panelKey);
  _activeSlashHandle = handle;
  return handle;
}

IconData slashMenuItemIcon(SelectionMenuItem item) {
  bool has(String token) =>
      item.keywords.any((k) => k.toLowerCase().contains(token));
  if (has('h1') || has('heading 1')) return LucideIcons.heading_1;
  if (has('h2') || has('heading 2')) return LucideIcons.heading_2;
  if (has('h3') || has('heading 3')) return LucideIcons.heading_3;
  if (has('bulleted')) return LucideIcons.list;
  if (has('numbered')) return LucideIcons.list_ordered;
  if (has('todo') || has('checkbox')) return LucideIcons.list_todo;
  if (has('quote')) return LucideIcons.quote;
  if (has('image')) return LucideIcons.image;
  if (has('code block') || has('代码')) return LucideIcons.code;
  if (has('equation') || has('math') || has('公式')) {
    return LucideIcons.square_function;
  }
  if (has('table')) return LucideIcons.table;
  if (has('divider') || has('horizontal rule')) return LucideIcons.minus;
  if (has('text')) return LucideIcons.type;
  return LucideIcons.plus;
}

class SlashMenuPanel extends StatefulWidget {
  const SlashMenuPanel({
    super.key,
    required this.editorState,
    required this.trigger,
    required this.groups,
    required this.service,
    required this.onClose,
  });

  final EditorState editorState;
  final SlashMenuTrigger trigger;
  final List<SlashMenuGroup> groups;
  final SelectionMenuService service;
  final VoidCallback onClose;

  @override
  State<SlashMenuPanel> createState() => _SlashMenuPanelState();
}

class _SlashMenuPanelState extends EditorPanelState<SlashMenuPanel> {
  static const double _kRowHeight = 40;
  static const double _kHeaderHeight = 28;

  @override
  VoidCallback? get onClosePanel => widget.onClose;

  @override
  EditorState? get panelEditorState => widget.editorState;

  StreamSubscription<EditorTransactionValue>? _subscription;

  final ScrollController _scrollController = ScrollController();

  String _query = '';
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _query = _queryFromEditor();
    _subscription = widget.editorState.transactionStream.listen((event) {
      if (event.$1 == TransactionTime.after) {
        _refreshQuery();
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  String _queryFromEditor() {
    final editorState = widget.editorState;
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) {
      return '';
    }
    final node = editorState.getNodeAtPath(selection.start.path);
    if (node == null || node.id != widget.trigger.nodeId) {
      return '';
    }
    final text = node.delta?.toPlainText() ?? '';
    final start = widget.trigger.startOffset;
    if (text.length < start + 1 || text.substring(start, start + 1) != '/') {
      return '';
    }
    return text.substring(start + 1);
  }

  void _refreshQuery() {
    final editorState = widget.editorState;
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) {
      widget.onClose();
      return;
    }
    final node = editorState.getNodeAtPath(selection.start.path);
    final text = node?.delta?.toPlainText() ?? '';
    final start = widget.trigger.startOffset;
    final prefixMissing =
        node == null ||
        node.id != widget.trigger.nodeId ||
        text.length < start + 1 ||
        text.substring(start, start + 1) != '/';
    if (prefixMissing) {
      widget.onClose();
      return;
    }
    final query = text.substring(start + 1);
    if (query != _query) {
      setState(() {
        _query = query;
        _selected = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollToSelected(0);
        }
      });
    }
  }

  List<(SlashMenuGroup, List<SelectionMenuItem>)> _visibleGroups() {
    final query = _query.trim().toLowerCase();
    return [
      for (final group in widget.groups)
        (
          group,
          group.items.where((item) {
            if (query.isEmpty) {
              return true;
            }
            return item.allKeywords.any((k) => k.contains(query));
          }).toList(growable: false),
        ),
    ].where((entry) => entry.$2.isNotEmpty).toList(growable: false);
  }

  List<SelectionMenuItem> get _visibleItems =>
      [for (final entry in _visibleGroups()) ...entry.$2];

  List<Widget> _buildChildren(AppLocalizations l10n) {
    final children = <Widget>[];
    var ordinal = 0;
    for (final (group, items) in _visibleGroups()) {
      children.add(_buildHeader(group.kind, l10n));
      for (final item in items) {
        children.add(_buildRow(item, ordinal));
        ordinal++;
      }
    }
    return children;
  }

  void _activate(SelectionMenuItem item) {
    item.handler(widget.editorState, widget.service, context);
    if (mounted) {
      widget.onClose();
    }
  }

  void _select(int index) {
    if (index == _selected) {
      return;
    }
    setState(() => _selected = index);
    _scrollToSelected(index);
  }

  double _offsetOfOrdinal(int ordinal) {
    var offset = 0.0;
    var seen = 0;
    for (final (_, items) in _visibleGroups()) {
      if (ordinal < seen + items.length) {
        return offset + _kHeaderHeight + (ordinal - seen) * _kRowHeight;
      }
      offset += _kHeaderHeight + items.length * _kRowHeight;
      seen += items.length;
    }
    return offset;
  }

  void _scrollToSelected(int index) {
    final controller = _scrollController;
    if (!controller.hasClients) {
      return;
    }
    final position = controller.position;
    const margin = 8.0;
    final top = _offsetOfOrdinal(index);
    final bottom = top + _kRowHeight;
    final viewTop = position.pixels;
    final viewBottom = viewTop + position.viewportDimension;
    double? target;
    if (top - margin < viewTop) {
      target = top - margin;
    } else if (bottom + margin > viewBottom) {
      target = bottom + margin - position.viewportDimension;
    }
    if (target == null) {
      return;
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 0.5) {
      return;
    }
    controller.animateTo(
      target,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  @override
  bool handlePanelKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return false;
    }
    final items = _visibleItems;
    if (items.isEmpty) {
      return super.handlePanelKey(event);
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.tab) {
      _select((_selected + 1) % items.length);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _select((_selected - 1 + items.length) % items.length);
      return true;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      _activate(items[_selected.clamp(0, items.length - 1)]);
      return true;
    }
    return super.handlePanelKey(event);
  }

  String _groupLabel(SlashMenuGroupKind kind, AppLocalizations l10n) {
    return switch (kind) {
      SlashMenuGroupKind.basic => l10n.slashGroupBasic,
      SlashMenuGroupKind.list => l10n.slashGroupList,
      SlashMenuGroupKind.embed => l10n.slashGroupEmbed,
      SlashMenuGroupKind.other => l10n.slashGroupOther,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final children = _buildChildren(l10n);

    return Container(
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
      child: children.isEmpty
          ? SizedBox(
              height: _kRowHeight,
              child: Center(
                child: Text(
                  l10n.slashMenuNoResults,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ),
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: ListView(
                shrinkWrap: true,
                controller: _scrollController,
                padding: const EdgeInsets.only(bottom: 6),
                children: children,
              ),
            ),
    );
  }

  Widget _buildHeader(SlashMenuGroupKind kind, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return SizedBox(
      height: _kHeaderHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            _groupLabel(kind, l10n),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.mutedForeground,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(SelectionMenuItem item, int ordinal) {
    return _SlashMenuRow(
      icon: slashMenuItemIcon(item),
      label: item.name,
      height: _kRowHeight,
      selected: _selected == ordinal,
      onHover: (hovering) {
        if (hovering) {
          _select(ordinal);
        }
      },
      onTap: () => _activate(item),
    );
  }
}

class _SlashMenuRow extends StatefulWidget {
  const _SlashMenuRow({
    required this.icon,
    required this.label,
    required this.height,
    required this.selected,
    required this.onHover,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double height;
  final bool selected;
  final ValueChanged<bool> onHover;
  final VoidCallback onTap;

  @override
  State<_SlashMenuRow> createState() => _SlashMenuRowState();
}

class _SlashMenuRowState extends State<_SlashMenuRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlighted = widget.selected || _hovering;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() {
        _hovering = true;
        widget.onHover(true);
      }),
      onExit: (_) => setState(() {
        _hovering = false;
        widget.onHover(false);
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: highlighted
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.label,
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
