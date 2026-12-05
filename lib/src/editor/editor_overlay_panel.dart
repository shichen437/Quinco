import 'dart:math' as math;

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

abstract class EditorPanelState<T extends StatefulWidget> extends State<T> {
  VoidCallback? get onClosePanel;

  EditorState? get panelEditorState => null;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_panelKeyHandler);
    final editorState = panelEditorState;
    if (editorState != null) {
      editorState.service.keyboardService?.disableShortcuts();
    }
  }

  @override
  void dispose() {
    final editorState = panelEditorState;
    editorState?.service.keyboardService?.enableShortcuts();
    HardwareKeyboard.instance.removeHandler(_panelKeyHandler);
    super.dispose();
  }

  bool _panelKeyHandler(KeyEvent event) => handlePanelKey(event);

  bool handlePanelKey(KeyEvent event) {
    if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      onClosePanel?.call();
      return true;
    }
    return false;
  }
}

class EditorOverlayPanelHandle {
  EditorOverlayPanelHandle._(this._closeAction);

  final void Function() _closeAction;

  bool _closed = false;
  OverlayEntry? _entry;

  bool get mounted => !_closed;

  void _attach(OverlayEntry entry) => _entry = entry;

  void close() {
    if (_closed) return;
    _closed = true;
    _closeAction();
  }

  void remove() => close();

  OverlayEntry get entry => _entry!;
}

EditorOverlayPanelHandle? showEditorOverlayPanel({
  required BuildContext context,
  required Offset position,
  double width = 300,
  double maxHeight = 420,
  double? height,
  double? anchorTopY,
  Rect? bounds,
  required Widget Function(VoidCallback close) panelBuilder,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  final mediaSize = MediaQuery.of(context).size;
  final limit = bounds ?? (Offset.zero & mediaSize);

  final panelHeight = math.min(height ?? maxHeight, maxHeight);

  var left = position.dx;
  final minLeft = limit.left + 8;
  final maxLeft = limit.right - width - 8;
  left = maxLeft < minLeft ? limit.left : left.clamp(minLeft, maxLeft);

  var top = position.dy;
  final belowSpace = limit.bottom - 8 - top;
  if (belowSpace < panelHeight) {
    final anchorY = anchorTopY ?? position.dy;
    final flippedTop = anchorY - 6 - panelHeight;
    final aboveSpace = anchorY - 6 - (limit.top + 8);
    if (flippedTop >= limit.top + 8) {
      top = flippedTop;
    } else if (aboveSpace >= belowSpace) {
      top = limit.top + 8;
    } else {
      top = math.max(limit.bottom - 8 - panelHeight, limit.top + 8);
    }
  }

  keepEditorFocusNotifier.increase();
  late final OverlayEntry entry;
  final handle = EditorOverlayPanelHandle._(() {
    keepEditorFocusNotifier.decrease();
    entry.remove();
  });

  entry = OverlayEntry(
    builder: (context) => Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: handle.close,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: left,
          top: top,
          width: width,
          child: panelBuilder(handle.close),
        ),
      ],
    ),
  );
  handle._attach(entry);
  overlay.insert(entry);
  return handle;
}
