import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/graph.dart';
import 'package:quinco/src/widgets/workspace_theme.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

const double _kMinScale = 0.15;
const double _kMaxScale = 3.0;

const double _kBaseRadius = 20.0;
const double _kMaxRadius = 40.0;
const double _kMinNodeGap = 26.0;

const double _kSleepEnergy = 0.05;
const double _kAngleOrderForce = 0.01;
const int _kAngleOrderWindow = 500;

const Duration _kOpenDelay = Duration(milliseconds: 280);

class GraphPage extends StatefulWidget {
  const GraphPage({
    super.key,
    required this.wid,
    this.onOpenDocument,
    this.repository,
    this.colorId,
  });

  final int? wid;

  final void Function(String docId)? onOpenDocument;

  final DocumentRepository? repository;

  final String? colorId;

  @override
  State<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends State<GraphPage>
    with SingleTickerProviderStateMixin {
  GraphData? _data;
  _ForceLayout? _layout;
  bool _loading = false;
  String? _error;

  final _ViewTransform _view = _ViewTransform();

  final _RepaintSignal _repaint = _RepaintSignal();

  Ticker? _ticker;

  String? _hoverId;
  bool _needsFit = false;
  Size _canvasSize = Size.zero;

  Timer? _openTimer;

  late final DocumentRepository _repository =
      widget.repository ?? Repositories.frb.document;

  int _dragIndex = -1;
  Offset _dragNodeStart = Offset.zero;
  _ViewTransform? _gestureStartView;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _openTimer?.cancel();
    _ticker?.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant GraphPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid) {
      _hoverId = null;
      _dragIndex = -1;
      _cancelPendingOpen();
      _load();
    }
  }

  Future<void> _load() async {
    final wid = widget.wid;
    if (wid == null) {
      setState(() {
        _data = null;
        _layout = null;
        _loading = false;
        _error = _l10n.errorNoWorkspace;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _repository.graph(wid: wid);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      _rebuildLayout();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _l10n.loadFailed(describeError(e, _l10n));
        _loading = false;
      });
    }
  }

  void _rebuildLayout() {
    final data = _data;
    _ticker?.stop();
    if (data == null) {
      _layout = null;
      return;
    }
    try {
      final index = <String, int>{
        for (var i = 0; i < data.nodes.length; i++) data.nodes[i].id: i,
      };
      final seen = <int>{};
      final edges = <List<int>>[];
      for (final edge in data.edges) {
        final target = edge.target;
        if (target == null) continue;
        final s = index[edge.source];
        final t = index[target];
        if (s == null || t == null || s == t) continue;
        final key = s * data.nodes.length + t;
        if (!seen.add(key)) continue;
        edges.add([s, t]);
      }
      final layout = _ForceLayout(nodes: data.nodes, edges: edges);
      _layout = layout;
      _needsFit = true;
      _hoverId = null;
      layout.runSteps(math.min(120, layout.maxTicks));
      _repaint.repaint();
      if (layout.running) {
        layout.settleTicksLeft = layout.maxTicks - layout.tickCount;
        layout.running = true;
        _ensureTicker();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _l10n.loadFailed(describeError(e, _l10n));
      });
    }
  }

  void _ensureTicker() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) _ticker!.start();
  }

  void _onTick(Duration elapsed) {
    final layout = _layout;
    if (layout == null) return;
    final dragging = layout.dragIndex >= 0;
    final settling = layout.settleTicksLeft > 0;
    if (!dragging && !settling) {
      _ticker?.stop();
      return;
    }
    if (!layout.running && !dragging) {
      layout.settleTicksLeft = 0;
      _ticker?.stop();
      return;
    }
    if (dragging) {
      layout.tick();
    } else {
      const batch = 40;
      var steps = layout.settleTicksLeft < batch
          ? layout.settleTicksLeft
          : batch;
      while (steps-- > 0 && layout.running) {
        layout.tick();
        layout.settleTicksLeft--;
      }
      if (layout.settleTicksLeft == 0) layout.running = false;
    }
    _repaint.repaint();
    if (!layout.running &&
        layout.dragIndex < 0 &&
        layout.settleTicksLeft == 0) {
      _ticker?.stop();
    }
  }

  void _fitView(Size canvas) {
    final layout = _layout;
    if (layout == null || layout.nodes.isEmpty) return;
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final node in layout.nodes) {
      final r = node.radius + 26;
      left = math.min(left, node.position.dx - r);
      top = math.min(top, node.position.dy - r);
      right = math.max(right, node.position.dx + r);
      bottom = math.max(bottom, node.position.dy + r);
    }
    final bbox = Rect.fromLTRB(left, top, right, bottom);
    const pad = 16.0;
    final scale = math
        .min(
          (canvas.width - pad * 2) / bbox.width,
          (canvas.height - pad * 2) / bbox.height,
        )
        .clamp(_kMinScale, 1.4)
        .toDouble();
    _view.scale = scale;
    _view.offset = canvas.center(Offset.zero) - bbox.center * scale;
  }

  void _onDoubleTap() {
    _cancelPendingOpen();
    if (_canvasSize == Size.zero) return;
    setState(() => _fitView(_canvasSize));
  }

  void _scheduleOpen(String docId) {
    _cancelPendingOpen();
    _openTimer = Timer(_kOpenDelay, () {
      widget.onOpenDocument?.call(docId);
    });
  }

  void _cancelPendingOpen() {
    _openTimer?.cancel();
    _openTimer = null;
  }

  int _hitTest(Offset screen) {
    final layout = _layout;
    if (layout == null) return -1;
    var best = -1;
    var bestDistance = double.infinity;
    for (var i = 0; i < layout.nodes.length; i++) {
      final node = layout.nodes[i];
      final center = node.position * _view.scale + _view.offset;
      final d = (center - screen).distance;
      final hitRadius = node.radius * _view.scale + 6;
      if (d <= hitRadius && d < bestDistance) {
        best = i;
        bestDistance = d;
      }
    }
    return best;
  }

  Offset _screenToWorld(Offset screen) => (screen - _view.offset) / _view.scale;

  void _onPointerHover(PointerHoverEvent event) {
    if (_layout == null) return;
    final index = _hitTest(event.localPosition);
    final id = index >= 0 ? _layout!.nodes[index].data.id : null;
    if (id != _hoverId) {
      setState(() => _hoverId = id);
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final delta = event.scrollDelta.dy;
    if (delta == 0) return;
    final oldScale = _view.scale;
    final newScale = (oldScale - delta * 0.0015 * oldScale).clamp(
      _kMinScale,
      _kMaxScale,
    );
    final focal = event.localPosition;
    setState(() {
      _view.offset = focal - (focal - _view.offset) * (newScale / oldScale);
      _view.scale = newScale.toDouble();
    });
  }

  void _onScaleStart(ScaleStartDetails details) {
    _cancelPendingOpen();
    _gestureStartView = _ViewTransform(
      offset: _view.offset,
      scale: _view.scale,
      focalPoint: details.localFocalPoint,
    );
    final index = _hitTest(details.localFocalPoint);
    if (index >= 0 && _layout != null) {
      _dragIndex = index;
      _dragNodeStart = _layout!.nodes[index].position;
      _layout!.dragIndex = index;
      _layout!.running = true;
      _ensureTicker();
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final layout = _layout;
    if (layout == null) return;
    if (_dragIndex >= 0 && details.pointerCount == 1) {
      final node = layout.nodes[_dragIndex];
      node.position = _screenToWorld(details.localFocalPoint);
      node.velocity = Offset.zero;
      _repaint.repaint();
      return;
    }
    final start = _gestureStartView;
    if (start == null) return;
    _view.offset = start.offset + (details.localFocalPoint - start.focalPoint);
    final newScale = (start.scale * details.scale).clamp(
      _kMinScale,
      _kMaxScale,
    );
    final focal = details.localFocalPoint;
    _view.offset = focal - (focal - _view.offset) * (newScale / start.scale);
    _view.scale = newScale.toDouble();
    _repaint.repaint();
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_dragIndex >= 0 && _layout != null) {
      final node = _layout!.nodes[_dragIndex];
      final moved = (node.position - _dragNodeStart).distance / _view.scale;
      _layout!.dragIndex = -1;
      _dragIndex = -1;
      _layout!.settleTicksLeft = 120;
      _layout!.running = true;
      _ensureTicker();
      if (moved < 6) {
        _scheduleOpen(node.data.id);
      }
    }
    _gestureStartView = null;
  }

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  @override
  Widget build(BuildContext context) {
    return _buildCanvas(Theme.of(context), AppLocalizations.of(context));
  }

  Widget _buildCanvas(ThemeData theme, AppLocalizations l10n) {
    if (_loading && _data == null) {
      return _CenteredHint(text: l10n.loading);
    }
    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.destructive),
        ),
      );
    }
    final data = _data;
    if (data == null || data.nodes.isEmpty) {
      return _CenteredHint(icon: LucideIcons.waypoints, text: l10n.noDocuments);
    }
    final layout = _layout;
    if (layout == null) {
      return _CenteredHint(text: l10n.loading);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvas = Size(constraints.maxWidth, constraints.maxHeight);
        _canvasSize = canvas;
        if (_needsFit && canvas.width > 0 && canvas.height > 0) {
          _needsFit = false;
          _fitView(canvas);
        }
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                onPointerHover: _onPointerHover,
                onPointerSignal: _onPointerSignal,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: _onScaleStart,
                  onScaleUpdate: _onScaleUpdate,
                  onScaleEnd: _onScaleEnd,
                  onDoubleTap: _onDoubleTap,
                  child: MouseRegion(
                    cursor: _hoverId != null
                        ? SystemMouseCursors.click
                        : MouseCursor.defer,
                    child: CustomPaint(
                      painter: _GraphPainter(
                        layout: layout,
                        view: _view,
                        theme: theme,
                        accentColor:
                            workspaceAccentColorOf(
                              widget.colorId,
                              theme.colorScheme.brightness,
                            ) ??
                            theme.colorScheme.primary,
                        l10n: l10n,
                        hoverId: _hoverId,
                        repaint: _repaint,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 18,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.card.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: theme.colorScheme.border.withValues(alpha: 0.6),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      data.nodes.length > 150
                          ? l10n.graphStatsDetailed(
                              data.nodes.length,
                              layout.edges.length,
                            )
                          : l10n.graphStats(
                              data.nodes.length,
                              layout.edges.length,
                            ),
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CenteredHint extends StatelessWidget {
  const _CenteredHint({required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 36,
              color: theme.colorScheme.mutedForeground.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewTransform {
  _ViewTransform({
    this.offset = Offset.zero,
    this.scale = 1.0,
    this.focalPoint = Offset.zero,
  });

  Offset offset;
  double scale;

  Offset focalPoint;
}

class _ForceLayout {
  _ForceLayout({required List<GraphNode> nodes, required this.edges})
    : nodes = [
        for (final node in nodes)
          _LayoutNode(data: node, position: Offset.zero),
      ] {
    for (final edge in edges) {
      this.nodes[edge[0]].degree++;
      this.nodes[edge[1]].degree++;
    }
    var radiusSum = 0.0;
    var maxRadius = _kBaseRadius;
    for (final node in this.nodes) {
      node.radius = _radiusForDegree(node.degree);
      radiusSum += node.radius;
      if (node.radius > maxRadius) maxRadius = node.radius;
    }
    _avgRadius = this.nodes.isEmpty
        ? _kBaseRadius
        : radiusSum / this.nodes.length;
    _maxRadius = maxRadius;
    _edgeRest = [
      for (final edge in edges)
        _restLength(this.nodes[edge[0]], this.nodes[edge[1]]),
    ];
    _maxRestLength = 0.0;
    for (final rest in _edgeRest) {
      if (rest > _maxRestLength) _maxRestLength = rest;
    }
    _adjacency = List<List<int>>.generate(this.nodes.length, (_) => []);
    for (var e = 0; e < edges.length; e++) {
      _adjacency[edges[e][0]].add(e);
      _adjacency[edges[e][1]].add(e);
    }
    final count = this.nodes.length;
    maxTicks = count > 250 ? 1400 : (count > 150 ? 1100 : 900);
    final spacing = 2 * _avgRadius + _kMinNodeGap + 10;
    final ring = math.max(140.0, count * spacing / (2 * math.pi));
    for (var i = 0; i < count; i++) {
      if (count == 1) {
        this.nodes[i].position = Offset.zero;
        continue;
      }
      final angle = 2 * math.pi * i / count - math.pi / 2;
      this.nodes[i].position =
          Offset(math.cos(angle), math.sin(angle)) * ring +
          Offset(_random.nextDouble() - 0.5, _random.nextDouble() - 0.5) * 24;
    }
    running = count > 0;
  }

  final List<_LayoutNode> nodes;
  final List<List<int>> edges;
  late final List<double> _edgeRest;

  double _avgRadius = _kBaseRadius;
  double _maxRadius = _kBaseRadius;
  double _maxRestLength = 110.0;
  late final int maxTicks;
  late final List<List<int>> _adjacency;

  int dragIndex = -1;
  int tickCount = 0;
  int settleTicksLeft = 0;

  bool running = false;

  void runSteps(int count) {
    for (var i = 0; i < count && running; i++) {
      tick();
    }
  }

  final math.Random _random = math.Random();

  static double _radiusForDegree(int degree) {
    if (degree <= 0) return _kBaseRadius;
    final scaled =
        _kBaseRadius * (1.0 + 0.26 * math.log(1 + degree) / math.ln2);
    return scaled.clamp(_kBaseRadius, _kMaxRadius);
  }

  static double _restLength(_LayoutNode a, _LayoutNode b) {
    final degreeSum = a.degree + b.degree;
    final base = 100.0 + 8.0 * math.sqrt(degreeSum.toDouble());
    final grown = base + (a.radius + b.radius - 2 * _kBaseRadius) * 0.8;
    return grown.clamp(96.0, 170.0);
  }

  void tick() {
    final n = nodes.length;
    if (n == 0) {
      running = false;
      return;
    }
    final forces = List<Offset>.filled(n, Offset.zero);

    final repulseK = 6800.0 * math.pow(_avgRadius / _kBaseRadius, 2).toDouble();
    final cutoff = math.max(360.0, 2.2 * _maxRestLength + 2 * _maxRadius);
    final cutoff2 = cutoff * cutoff;
    for (var i = 0; i < n; i++) {
      final pi = nodes[i].position;
      for (var j = i + 1; j < n; j++) {
        var dx = pi.dx - nodes[j].position.dx;
        var dy = pi.dy - nodes[j].position.dy;
        var d2 = dx * dx + dy * dy;
        if (d2 < 1) {
          dx = _random.nextDouble() - 0.5;
          dy = _random.nextDouble() - 0.5;
          d2 = dx * dx + dy * dy + 0.01;
        }
        if (d2 > cutoff2) continue;
        final d = math.sqrt(d2);
        final f = repulseK / d2;
        final fx = dx / d * f;
        final fy = dy / d * f;
        forces[i] = forces[i] + Offset(fx, fy);
        forces[j] = forces[j] - Offset(fx, fy);
      }
    }

    const stiffness = 0.02;
    for (var e = 0; e < edges.length; e++) {
      final a = nodes[edges[e][0]];
      final b = nodes[edges[e][1]];
      final delta = b.position - a.position;
      final d = delta.distance;
      if (d < 0.01) continue;
      final f = stiffness * (d - _edgeRest[e]);
      final dir = delta / d;
      forces[edges[e][0]] = forces[edges[e][0]] + dir * f;
      forces[edges[e][1]] = forces[edges[e][1]] - dir * f;
    }

    if (tickCount < _kAngleOrderWindow) {
      _applyAngleOrderingForces(forces);
    }

    const centerPull = 0.004;
    for (var i = 0; i < n; i++) {
      forces[i] = forces[i] - nodes[i].position * centerPull;
    }

    var energy = 0.0;
    for (var i = 0; i < n; i++) {
      if (i == dragIndex) {
        nodes[i].velocity = Offset.zero;
        continue;
      }
      var v = (nodes[i].velocity + forces[i]) * 0.82;
      final speed = v.distance;
      if (speed > 24) {
        v = v / speed * 24;
      }
      nodes[i].velocity = v;
      nodes[i].position = nodes[i].position + v;
      energy += speed * speed;
    }
    tickCount++;
    final threshold = n > 300 ? _kSleepEnergy * 4 : _kSleepEnergy;
    if (energy / n < threshold || tickCount >= maxTicks) {
      running = false;
    }
  }

  void _applyAngleOrderingForces(List<Offset> forces) {
    for (var v = 0; v < nodes.length; v++) {
      if (v == dragIndex) continue;
      final edgeIds = _adjacency[v];
      final m = edgeIds.length;
      if (m < 2) continue;
      final center = nodes[v].position;
      final entries = <MapEntry<int, double>>[];
      for (final e in edgeIds) {
        final otherId = edges[e][0] == v ? edges[e][1] : edges[e][0];
        final other = nodes[otherId];
        final angle = math.atan2(
          other.position.dy - center.dy,
          other.position.dx - center.dx,
        );
        entries.add(MapEntry(otherId, angle));
      }
      entries.sort((a, b) => a.value.compareTo(b.value));
      var sx = 0.0;
      var sy = 0.0;
      for (final entry in entries) {
        sx += math.cos(entry.value);
        sy += math.sin(entry.value);
      }
      final base = math.atan2(sy, sx);
      final step = 2 * math.pi / m;
      for (var rank = 0; rank < m; rank++) {
        final target = base + (rank - (m - 1) / 2) * step;
        final u = entries[rank].key;
        if (u == dragIndex) continue;
        var edgeId = -1;
        for (final e in edgeIds) {
          if ((edges[e][0] == v && edges[e][1] == u) ||
              (edges[e][0] == u && edges[e][1] == v)) {
            edgeId = e;
            break;
          }
        }
        if (edgeId < 0) continue;
        final rest = _edgeRest[edgeId];
        final tx = center.dx + math.cos(target) * rest;
        final ty = center.dy + math.sin(target) * rest;
        final du = nodes[u].position;
        forces[u] =
            forces[u] + Offset(tx - du.dx, ty - du.dy) * _kAngleOrderForce;
      }
    }
  }
}

class _RepaintSignal extends ChangeNotifier {
  void repaint() => notifyListeners();
}

class _LayoutNode {
  _LayoutNode({required this.data, required this.position});

  final GraphNode data;
  Offset position;
  Offset velocity = Offset.zero;
  int degree = 0;
  double radius = _kBaseRadius;

  TextPainter? labelPainter;
  Color? labelColor;

  String? labelLocale;
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.layout,
    required this.view,
    required this.theme,
    required this.accentColor,
    required this.l10n,
    required this.hoverId,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final _ForceLayout layout;
  final _ViewTransform view;
  final ThemeData theme;
  final Color accentColor;
  final AppLocalizations l10n;
  final String? hoverId;

  bool get _dense => layout.nodes.length > 150;
  bool get _showLabels => !(_dense && view.scale < 0.6);
  bool get _showArrows => !(layout.nodes.length > 80 && view.scale < 0.45);
  bool get _onlyHoveredEdges => layout.nodes.length > 250 && view.scale < 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(view.offset.dx, view.offset.dy);
    canvas.scale(view.scale, view.scale);
    _paintEdges(canvas);
    _paintNodes(canvas);
    canvas.restore();
  }

  void _paintEdges(Canvas canvas) {
    for (final edge in layout.edges) {
      final a = layout.nodes[edge[0]];
      final b = layout.nodes[edge[1]];
      final hovered =
          hoverId != null && (a.data.id == hoverId || b.data.id == hoverId);
      if (_onlyHoveredEdges && !hovered) continue;
      final paint = Paint()
        ..color = (hovered ? accentColor : theme.colorScheme.mutedForeground)
            .withValues(alpha: hovered ? 1.0 : 0.4)
        ..strokeWidth = hovered ? 1.8 : 1.0
        ..strokeCap = StrokeCap.round;

      final delta = b.position - a.position;
      final d = delta.distance;
      if (d < 0.01) continue;
      final dir = delta / d;
      final start = a.position + dir * a.radius;
      final end = b.position - dir * (b.radius + 4);
      final span = (end - start).distance;
      if (span <= 0) continue;

      final mid = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
      final sign = _edgeBendSign(a.data.id, b.data.id);
      final bend = (span * 0.14).clamp(4.0, 26.0) * sign;
      final ctrl = mid + Offset(-dir.dy, dir.dx) * bend;
      final edgePath = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
      canvas.drawPath(edgePath, paint);
      if (!_showArrows) continue;

      final arrowDelta = end - ctrl;
      final ad = arrowDelta.distance;
      if (ad < 0.01) continue;
      final arrowDir = arrowDelta / ad;
      const arrowLen = 7.0;
      const arrowWidth = 3.5;
      final perp = Offset(-arrowDir.dy, arrowDir.dx);
      final path = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(
          end.dx - arrowDir.dx * arrowLen + perp.dx * arrowWidth,
          end.dy - arrowDir.dy * arrowLen + perp.dy * arrowWidth,
        )
        ..lineTo(
          end.dx - arrowDir.dx * arrowLen - perp.dx * arrowWidth,
          end.dy - arrowDir.dy * arrowLen - perp.dy * arrowWidth,
        )
        ..close();
      canvas.drawPath(path, Paint()..color = paint.color);
    }
  }

  static int _edgeBendSign(String a, String b) {
    final hash = a.hashCode ^ (b.hashCode * 31);
    return hash.isEven ? 1 : -1;
  }

  void _paintNodes(Canvas canvas) {
    for (final node in layout.nodes) {
      final hovered = node.data.id == hoverId;
      final r = node.radius * (hovered ? 1.1 : 1.0);
      final center = node.position;

      if (hovered) {
        canvas.drawCircle(
          center,
          r + 3,
          Paint()..color = accentColor.withValues(alpha: 0.2),
        );
        canvas.drawCircle(center, r, Paint()..color = accentColor);
      } else {
        canvas.drawCircle(
          center,
          r,
          Paint()..color = accentColor.withValues(alpha: 0.38),
        );
      }

      if (!_showLabels && !hovered) continue;
      final labelColor = hovered
          ? theme.colorScheme.foreground
          : theme.colorScheme.mutedForeground;
      final label = _labelPainterFor(node, labelColor);
      label.paint(
        canvas,
        Offset(center.dx - label.width / 2, center.dy + r + 5),
      );
    }
  }

  TextPainter _labelPainterFor(_LayoutNode node, Color color) {
    final cached = node.labelPainter;
    if (cached != null &&
        node.labelColor == color &&
        node.labelLocale == l10n.locale.languageCode) {
      return cached;
    }
    final title = (node.data.title == null || node.data.title!.isEmpty)
        ? l10n.untitled
        : node.data.title!;
    final tp = TextPainter(
      text: TextSpan(
        text: title,
        style: TextStyle(fontSize: 11, color: color),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 120);
    node.labelPainter = tp;
    node.labelColor = color;
    node.labelLocale = l10n.locale.languageCode;
    return tp;
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) => true;
}
