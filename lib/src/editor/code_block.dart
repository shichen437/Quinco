import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter_highlight/theme_map.dart' show themeMap;
import 'package:flutter/widgets.dart' show Column, Row;
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:highlight/highlight.dart' show highlight;
import 'package:quinco/src/editor/code_block_panel.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class CodeBlockKeys {
  const CodeBlockKeys._();

  static const String type = 'code_block';

  static const String delta = blockComponentDelta;

  static const String language = 'language';

  static const String theme = 'theme';
}

const String kDefaultCodeLanguage = 'plaintext';

const String kDefaultCodeTheme = 'atom-one-dark';

const List<String> kCodeLanguages = [
  kDefaultCodeLanguage,
  'dart',
  'javascript',
  'typescript',
  'python',
  'go',
  'rust',
  'java',
  'kotlin',
  'swift',
  'c',
  'cpp',
  'cs',
  'objectivec',
  'php',
  'ruby',
  'sql',
  'bash',
  'powershell',
  'html',
  'xml',
  'css',
  'scss',
  'json',
  'yaml',
  'ini',
  'markdown',
  'vue',
  'dockerfile',
  'graphql',
  'diff',
];

const List<String> kCodeThemes = [
  'atom-one-dark',
  'dracula',
  'darcula',
  'monokai',
  'nord',
  'night-owl',
  'gruvbox-dark',
  'solarized-dark',
  'github',
  'xcode',
  'idea',
  'vs',
  'vs2015',
  'railscasts',
  'obsidian',
  'atom-one-light',
  'gruvbox-light',
  'solarized-light',
];

String codeLanguageLabel(AppLocalizations l10n, String language) =>
    switch (language) {
      kDefaultCodeLanguage => l10n.plainText,
      'cpp' => 'C++',
      'cs' => 'C#',
      'objectivec' => 'Objective-C',
      'ini' => 'INI',
      _ => language,
    };

Node codeBlockNode({
  String? text,
  String? language,
  String? theme,
}) =>
    Node(
      type: CodeBlockKeys.type,
      attributes: {
        CodeBlockKeys.delta: (Delta()..insert(text ?? '')).toJson(),
        if (language != null && language.isNotEmpty)
          CodeBlockKeys.language: language,
        if (theme != null && theme.isNotEmpty) CodeBlockKeys.theme: theme,
      },
    );

String codeBlockLanguageOf(Node node) {
  final value = node.attributes[CodeBlockKeys.language] as String?;
  if (value == null || value.trim().isEmpty) return kDefaultCodeLanguage;
  return value;
}

String codeBlockThemeOf(Node node) {
  final value = node.attributes[CodeBlockKeys.theme] as String?;
  if (value == null || value.trim().isEmpty) return kDefaultCodeTheme;
  return themeMap.containsKey(value) ? value : kDefaultCodeTheme;
}

List<TextSpan> highlightCodeSpans(String code, String language, String theme) {
  if (code.isEmpty ||
      language.isEmpty ||
      language == kDefaultCodeLanguage) {
    return const [];
  }
  final styles = themeMap[theme] ?? themeMap[kDefaultCodeTheme]!;
  final nodes = highlight.parse(code, language: language).nodes ??
      const <dynamic>[];
  return _convertNodes(nodes, styles);
}

List<TextSpan> _convertNodes(
  List<dynamic> nodes,
  Map<String, TextStyle> styles,
) {
  final spans = <TextSpan>[];
  var currentSpans = spans;
  final stack = <List<TextSpan>>[];

  void traverse(dynamic node) {
    final value = node.value as String?;
    final className = node.className as String?;
    final children = node.children as List<dynamic>?;
    if (value != null) {
      currentSpans.add(
        className == null
            ? TextSpan(text: value)
            : TextSpan(text: value, style: styles[className]),
      );
    } else if (children != null) {
      final childSpans = <TextSpan>[];
      currentSpans.add(TextSpan(children: childSpans, style: styles[className]));
      stack.add(currentSpans);
      currentSpans = childSpans;
      for (final child in children) {
        traverse(child);
      }
      currentSpans = stack.isEmpty ? spans : stack.removeLast();
    }
  }

  for (final node in nodes) {
    traverse(node);
  }
  return spans;
}

const TextStyle _codeTextStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 13.0,
  height: 1.55,
  color: Color(0xFFDCE3EC),
);

const TextStyle _codePlaceholderStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 13.0,
  height: 1.55,
  color: Color(0xFF7A8494),
);

EdgeInsets _codePadding(Node node) => const EdgeInsets.symmetric(vertical: 2.0);

TextStyle _codeTextStyleBuilder(Node node, {TextSpan? textSpan}) =>
    _codeTextStyle;

TextStyle _codePlaceholderStyleBuilder(
  Node node, {
  TextSpan? textSpan,
}) =>
    _codePlaceholderStyle;

class CodeBlockComponentBuilder extends BlockComponentBuilder {
  CodeBlockComponentBuilder({
    super.configuration = const BlockComponentConfiguration(
      padding: _codePadding,
      textStyle: _codeTextStyleBuilder,
      placeholderTextStyle: _codePlaceholderStyleBuilder,
    ),
  });

  @override
  BlockComponentWidget build(BlockComponentContext blockComponentContext) {
    final node = blockComponentContext.node;
    return CodeBlockComponentWidget(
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
  BlockComponentValidate get validate => (node) => node.delta != null;
}

class CodeBlockComponentWidget extends BlockComponentStatefulWidget {
  const CodeBlockComponentWidget({
    super.key,
    required super.node,
    super.showActions,
    super.actionBuilder,
    super.actionTrailingBuilder,
    super.configuration = const BlockComponentConfiguration(),
  });

  @override
  State<CodeBlockComponentWidget> createState() =>
      _CodeBlockComponentWidgetState();
}

class _CodeBlockComponentWidgetState extends State<CodeBlockComponentWidget>
    with
        SelectableMixin,
        DefaultSelectableMixin,
        BlockComponentConfigurable,
        BlockComponentBackgroundColorMixin,
        NestedBlockComponentStatefulWidgetMixin,
        BlockComponentTextDirectionMixin {
  @override
  final forwardKey = GlobalKey(debugLabel: 'quinco_code_rich_text');

  @override
  GlobalKey<State<StatefulWidget>> blockComponentKey = GlobalKey(
    debugLabel: CodeBlockKeys.type,
  );

  AppLocalizations _l10n = const AppLocalizationsZh();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l10n = AppLocalizations.of(context);
  }

  @override
  BlockComponentConfiguration get configuration =>
      widget.configuration.copyWith(
        placeholderText: (node) => _l10n.codePlaceholder,
      );

  @override
  Node get node => widget.node;

  @override
  GlobalKey<State<StatefulWidget>> get containerKey => widget.node.key;

  bool _showPlaceholder = false;

  String _highlightKey = '';
  List<TextSpan> _highlightSpans = const [];

  final GlobalKey _languageAnchorKey = GlobalKey();
  final GlobalKey _themeAnchorKey = GlobalKey();

  String get _language => codeBlockLanguageOf(widget.node);

  String get _theme => codeBlockThemeOf(widget.node);

  @override
  void initState() {
    super.initState();
    editorState.selectionNotifier.addListener(_onSelectionChange);
    _onSelectionChange();
  }

  @override
  void dispose() {
    editorState.selectionNotifier.removeListener(_onSelectionChange);
    super.dispose();
  }

  void _onSelectionChange() {
    final selection = editorState.selection;
    final showPlaceholder = selection != null &&
        selection.isSingle &&
        selection.start.path.equals(node.path);
    if (showPlaceholder != _showPlaceholder) {
      setState(() => _showPlaceholder = showPlaceholder);
    }
  }

  void _rebuildHighlight() {
    final text = widget.node.delta?.toPlainText() ?? '';
    final key = '$_language|$_theme|$text';
    if (key == _highlightKey) return;
    _highlightKey = key;
    _highlightSpans = highlightCodeSpans(text, _language, _theme);
  }

  TextSpan _decorateTextSpan(TextSpan textSpan) {
    _rebuildHighlight();
    final base = textStyleWithTextSpan(textSpan: textSpan).merge(
      themeMap[_theme]?['root'],
    );
    if (_highlightSpans.isEmpty) {
      return textSpan.updateTextStyle(base);
    }
    return TextSpan(style: base, children: _highlightSpans);
  }

  Color _translucentOn(Color background) => background.computeLuminance() > 0.5
      ? Colors.black.withValues(alpha: 0.12)
      : Colors.white.withValues(alpha: 0.14);

  Widget _buildHeader(ColorScheme scheme, Color background, Color foreground) {
    return SizedBox(
      height: 32.0,
      child: Row(
        children: [
          _buildLanguageButton(scheme, background, foreground),
          const SizedBox(width: 4.0),
          _buildThemeButton(scheme, background, foreground),
        ],
      ),
    );
  }

  Widget _buildLanguageButton(
    ColorScheme scheme,
    Color background,
    Color foreground,
  ) {
    final label = codeLanguageLabel(_l10n, _language);
    return Clickable(
      onPressed: _openLanguagePanel,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(6.0),
          );
        }
        return null;
      }),
      child: Container(
        key: _languageAnchorKey,
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
        decoration: BoxDecoration(
          color: _translucentOn(background),
          borderRadius: BorderRadius.circular(6.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.code,
              size: 12.0,
              color: foreground.withValues(alpha: 0.95),
            ),
            const SizedBox(width: 4.0),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.0,
                color: foreground.withValues(alpha: 0.95),
              ),
            ),
            const SizedBox(width: 3.0),
            Icon(
              LucideIcons.chevron_down,
              size: 11.0,
              color: foreground.withValues(alpha: 0.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeButton(
    ColorScheme scheme,
    Color background,
    Color foreground,
  ) {
    return Clickable(
      onPressed: _openThemePanel,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(6.0),
          );
        }
        return null;
      }),
      child: Padding(
        key: _themeAnchorKey,
        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 3.0),
        child: Icon(
          LucideIcons.palette,
          size: 14.0,
          color: foreground.withValues(alpha: 0.9),
        ),
      ),
    );
  }

  void _openLanguagePanel() {
    final anchor = _rectOf(_languageAnchorKey);
    if (anchor == null) return;
    showCodeBlockLanguagePanel(
      context: context,
      anchor: anchor,
      currentLanguage: _language,
      onSelectLanguage: (language) =>
          _updateAttribute(CodeBlockKeys.language, language),
    );
  }

  void _openThemePanel() {
    final anchor = _rectOf(_themeAnchorKey);
    if (anchor == null) return;
    showCodeBlockThemePanel(
      context: context,
      anchor: anchor,
      currentTheme: _theme,
      onSelectTheme: (themeName) =>
          _updateAttribute(CodeBlockKeys.theme, themeName),
    );
  }

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _updateAttribute(String key, String value) {
    final transaction = editorState.transaction
      ..updateNode(widget.node, {key: value});
    editorState.apply(transaction);
  }

  @override
  Widget buildComponent(
    BuildContext context, {
    bool withBackgroundColor = true,
  }) {
    final textDirection = calculateTextDirection(
      layoutDirection: Directionality.maybeOf(context),
    );
    final scheme = Theme.of(context).colorScheme;

    _rebuildHighlight();
    final themeStyles = themeMap[_theme] ?? themeMap[kDefaultCodeTheme]!;
    final rootStyle = themeStyles['root'];
    final background =
        rootStyle?.backgroundColor ?? const Color(0xFF1E222A);
    final foreground = rootStyle?.color ?? const Color(0xFFDCE3EC);

    Widget child = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: Colors.black.withValues(alpha: 0.1)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(scheme, background, foreground),
          Container(height: 1.0, color: _translucentOn(background)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10.0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: AppFlowyRichText(
                key: forwardKey,
                delegate: this,
                node: widget.node,
                editorState: editorState,
                textAlign: TextAlign.start,
                lineHeight: 1.55,
                placeholderText: _showPlaceholder ? placeholderText : ' ',
                textSpanDecorator: _decorateTextSpan,
                placeholderTextSpanDecorator: (textSpan) =>
                    textSpan.updateTextStyle(
                  placeholderTextStyleWithTextSpan(textSpan: textSpan),
                ),
                textDirection: textDirection,
                cursorColor: foreground,
                selectionColor: foreground.withValues(alpha: 0.3),
                cursorWidth: editorState.editorStyle.cursorWidth,
              ),
            ),
          ),
        ],
      ),
    );

    child = Container(
      key: blockComponentKey,
      decoration: withBackgroundColor ? decoration : null,
      padding: padding,
      child: child,
    );

    child = BlockSelectionContainer(
      node: node,
      delegate: this,
      listenable: editorState.selectionNotifier,
      remoteSelection: editorState.remoteSelections,
      blockColor: editorState.editorStyle.selectionColor,
      supportTypes: const [BlockSelectionType.block],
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
}

List<CharacterShortcutEvent> codeBlockCharacterShortcutEvents() => [
      enterInCodeBlock,
      ..._ignoreMarkdownTriggersInCodeBlock,
    ];

final CharacterShortcutEvent enterInCodeBlock = CharacterShortcutEvent(
  key: 'quinco.enterInCodeBlock',
  character: '\n',
  handler: (editorState) async {
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) {
      return false;
    }
    final node = editorState.getNodeAtPath(selection.end.path);
    if (node == null || node.type != CodeBlockKeys.type) {
      return false;
    }
    final delta = node.delta;
    if (delta == null) {
      return false;
    }
    final text = delta.toPlainText();
    final offset = selection.end.offset;
    final before = text.substring(0, offset.clamp(0, text.length));
    final lineStart = before.lastIndexOf('\n') + 1;
    final linePrefix = before.substring(lineStart);
    final indent = linePrefix.length - linePrefix.trimLeft().length;

    final transaction = editorState.transaction
      ..insertText(node, offset, '\n${' ' * indent}');
    await editorState.apply(transaction);
    return true;
  },
);

final List<CharacterShortcutEvent> _ignoreMarkdownTriggersInCodeBlock = [
  '/',
  '_',
  '*',
  '~',
  '-',
].map((character) {
  return CharacterShortcutEvent(
    key: 'quinco.ignoreInCodeBlock.$character',
    character: character,
    handler: (editorState) async {
      final selection = editorState.selection;
      if (selection == null || !selection.isCollapsed) {
        return false;
      }
      final node = editorState.getNodeAtPath(selection.end.path);
      if (node == null || node.type != CodeBlockKeys.type) {
        return false;
      }
      await editorState.insertTextAtCurrentSelection(character);
      return true;
    },
  );
}).toList();

List<CommandShortcutEvent> codeBlockCommandShortcutEvents() => [
      shiftEnterToLeaveCodeBlock,
      tabInCodeBlock,
      shiftTabInCodeBlock,
    ];

final CommandShortcutEvent shiftEnterToLeaveCodeBlock = CommandShortcutEvent(
  key: 'quinco.shiftEnterLeaveCodeBlock',
  command: 'shift+enter',
  getDescription: () =>
      (AppLocalizations.instance ?? const AppLocalizationsZh())
          .insertParagraphAfterCode,
  handler: _shiftEnterHandler,
);

KeyEventResult _shiftEnterHandler(EditorState editorState) {
  final selection = editorState.selection;
  if (selection == null || !selection.isCollapsed) {
    return KeyEventResult.ignored;
  }
  final node = editorState.getNodeAtPath(selection.end.path);
  final delta = node?.delta;
  if (node == null || delta == null || node.type != CodeBlockKeys.type) {
    return KeyEventResult.ignored;
  }
  final sliced = delta.slice(selection.end.offset);
  final transaction = editorState.transaction
    ..deleteText(
      node,
      selection.end.offset,
      delta.length - selection.end.offset,
    )
    ..insertNode(
      selection.end.path.next,
      paragraphNode(attributes: {blockComponentDelta: sliced.toJson()}),
    )
    ..afterSelection = Selection.collapsed(
      Position(path: selection.end.path.next),
    );
  editorState.apply(transaction);
  return KeyEventResult.handled;
}

final CommandShortcutEvent tabInCodeBlock = CommandShortcutEvent(
  key: 'quinco.tabInCodeBlock',
  command: 'tab',
  getDescription: () =>
      (AppLocalizations.instance ?? const AppLocalizationsZh()).indentInCode,
  handler: (editorState) => _indentLines(editorState, true),
);

final CommandShortcutEvent shiftTabInCodeBlock = CommandShortcutEvent(
  key: 'quinco.shiftTabInCodeBlock',
  command: 'shift+tab',
  getDescription: () =>
      (AppLocalizations.instance ?? const AppLocalizationsZh()).outdentInCode,
  handler: (editorState) => _indentLines(editorState, false),
);

const String _twoSpaces = '  ';

KeyEventResult _indentLines(EditorState editorState, bool shouldIndent) {
  final selection = editorState.selection;
  if (selection == null) {
    return KeyEventResult.ignored;
  }
  final node = editorState.getNodeAtPath(selection.end.path);
  final delta = node?.delta;
  if (node == null || delta == null || node.type != CodeBlockKeys.type) {
    return KeyEventResult.ignored;
  }

  final start = selection.start.offset;
  final end = selection.end.offset;
  final text = delta.toPlainText();

  if (selection.isCollapsed) {
    if (!shouldIndent) {
      final before = text.substring(0, end);
      final lineStart = before.lastIndexOf('\n') + 1;
      final removable = (end - lineStart).clamp(0, 2);
      if (removable == 0) {
        return KeyEventResult.ignored;
      }
      final deleteCount =
          text.substring(lineStart, end).startsWith(' ')
              ? removable
              : removable - 1;
      if (deleteCount <= 0) {
        return KeyEventResult.ignored;
      }
      final transaction = editorState.transaction
        ..deleteText(node, end - deleteCount, deleteCount);
      editorState.apply(transaction);
      return KeyEventResult.handled;
    }
    final transaction = editorState.transaction
      ..insertText(node, end, _twoSpaces);
    editorState.apply(transaction);
    return KeyEventResult.handled;
  }

  final lines = text.split('\n');
  var index = 0;
  final edits = <(int, int)>[];
  for (final line in lines) {
    final lineEnd = index + line.length;
    final overlaps = start < lineEnd && end > index;
    if (overlaps) {
      if (shouldIndent) {
        if (line.trim().isNotEmpty) {
          edits.add((index, 2));
        }
      } else if (line.startsWith(_twoSpaces)) {
        edits.add((index, -2));
      } else if (line.startsWith(' ')) {
        edits.add((index, -1));
      }
    }
    index = lineEnd + 1;
  }
  if (edits.isEmpty) {
    return KeyEventResult.ignored;
  }
  final transaction = editorState.transaction;
  for (final (offset, length) in edits.reversed) {
    if (length > 0) {
      transaction.insertText(node, offset, _twoSpaces);
    } else {
      transaction.deleteText(node, offset, -length);
    }
  }
  editorState.apply(transaction);
  return KeyEventResult.handled;
}

SelectionMenuItem codeBlockMenuItem() => SelectionMenuItem(
      getName: () =>
          (AppLocalizations.instance ?? const AppLocalizationsZh())
              .codeBlockName,
      keywords: const ['code', 'code block', '代码', '代码块'],
      icon: (editorState, isSelected, style) => Icon(
        LucideIcons.code,
        size: 18.0,
        color: isSelected
            ? style.selectionMenuItemSelectedIconColor
            : style.selectionMenuItemIconColor,
      ),
      handler: (editorState, _, _) {
        insertNodeAfterSelection(editorState, codeBlockNode());
      },
    );
