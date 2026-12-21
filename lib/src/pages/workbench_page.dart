import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/space_checkup.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/utils/formatters.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../widgets/document_filter_panel.dart';
import '../widgets/tag_colors.dart';

class WorkbenchPage extends StatefulWidget {
  const WorkbenchPage({
    super.key,
    required this.wid,
    required this.onOpenDocument,
    required this.onSelectTag,
    this.onShowAllDocuments,
    this.onShowFilteredDocuments,
    this.onShowTrash,
    this.loadOverview,
    this.loadCheckup,
  });

  final int? wid;

  final ValueChanged<Document> onOpenDocument;

  final ValueChanged<TagUsage> onSelectTag;

  final VoidCallback? onShowAllDocuments;

  final ValueChanged<DocumentFilterDraft>? onShowFilteredDocuments;

  final VoidCallback? onShowTrash;

  final Future<DocumentOverview> Function(int? wid)? loadOverview;

  final Future<SpaceCheckupStats> Function(int? wid)? loadCheckup;

  @override
  State<WorkbenchPage> createState() => _WorkbenchPageState();
}

class _WorkbenchPageState extends State<WorkbenchPage> {
  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  DocumentOverview? _overview;
  SpaceCheckupStats? _checkup;
  bool _loading = false;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant WorkbenchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid) _load();
  }

  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (silent) {
        _refreshing = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      final data = await (widget.loadOverview ?? _defaultLoadOverview)(
        widget.wid,
      );
      if (!mounted) return;
      setState(() {
        _overview = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _l10n.loadFailed(describeError(e, _l10n));
        _loading = false;
      });
    }
    await _reloadCheckup();
  }

  Future<void> _reloadCheckup() async {
    try {
      final stats = await (widget.loadCheckup ?? _defaultLoadCheckup)(
        widget.wid,
      );
      if (!mounted) return;
      setState(() => _checkup = stats);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<DocumentOverview> _defaultLoadOverview(int? wid) =>
      Repositories.frb.document.overview(wid: wid);

  Future<SpaceCheckupStats> _defaultLoadCheckup(int? wid) =>
      Repositories.frb.document.spaceCheckup(wid: wid);

  void _showFiltered(DocumentFilterDraft filter) =>
      widget.onShowFilteredDocuments?.call(filter);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(20),
      child: _buildBody(theme, l10n),
    );
  }

  Widget _buildBody(ThemeData theme, AppLocalizations l10n) {
    if (_loading && _overview == null) {
      return Center(
        child: Text(
          l10n.loading,
          style: TextStyle(
            fontSize: 13,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      );
    }
    if (_error != null && _overview == null) {
      return Center(
        child: Text(
          _error!,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.destructive),
        ),
      );
    }
    final overview = _overview;
    if (overview == null) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 960
            ? 4
            : constraints.maxWidth >= 620
            ? 2
            : 1;
        const spacing = 12.0;
        final hPad = constraints.maxWidth >= 512 ? 32.0 : 16.0;
        final contentWidth = constraints.maxWidth - hPad * 2;
        final statWidth =
            (contentWidth - spacing * (columns - 1)) / columns;
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.greeting(DateTime.now().hour),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _StatCard(
                      width: statWidth,
                      icon: LucideIcons.files,
                      label: l10n.totalDocuments,
                      value: overview.total,
                      onTap: widget.onShowAllDocuments,
                    ),
                    _StatCard(
                      width: statWidth,
                      icon: LucideIcons.calendar_plus,
                      label: l10n.newIn7Days,
                      value: overview.recentTotal,
                      onTap: () => _showFiltered(
                        DocumentFilterDraft(
                          created: const DateRangeSelection(
                            kind: DateRangeKind.last7Days,
                          ),
                        ),
                      ),
                    ),
                    _StatCard(
                      width: statWidth,
                      icon: LucideIcons.star,
                      label: l10n.favorites,
                      value: overview.favoriteTotal,
                      onTap: () =>
                          _showFiltered(DocumentFilterDraft(favorite: 1)),
                    ),
                    _StatCard(
                      width: statWidth,
                      icon: LucideIcons.trash,
                      label: l10n.trash,
                      value: overview.trashTotal,
                      onTap: widget.onShowTrash,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _SpaceCheckupCard(
                  columns: columns,
                  spacing: spacing,
                  title: l10n.spaceCheckup,
                  healthyLabel: l10n.spaceCheckupHealthy,
                  warningLabel: l10n.spaceCheckupWarning,
                  criticalLabel: l10n.spaceCheckupCritical,
                  refreshTooltip: l10n.spaceCheckupRefresh,
                  refreshing: _refreshing,
                  onRefresh: () => _load(silent: true),
                  items: [
                    _CheckupItemData(
                      icon: LucideIcons.unlink,
                      label: l10n.orphanDocuments,
                      value: _checkup?.orphanDocuments.toInt() ?? 0,
                    ),
                    _CheckupItemData(
                      icon: LucideIcons.tag,
                      label: l10n.orphanTags,
                      value: _checkup?.orphanTags.toInt() ?? 0,
                    ),
                    _CheckupItemData(
                      icon: LucideIcons.file_minus,
                      label: l10n.emptyDocuments,
                      value: _checkup?.emptyDocuments.toInt() ?? 0,
                      onTap: () =>
                          _showFiltered(DocumentFilterDraft(anomaly: 1)),
                    ),
                    _CheckupItemData(
                      icon: LucideIcons.file_pen,
                      label: l10n.untitledDocuments,
                      value: _checkup?.untitledDocuments.toInt() ?? 0,
                      onTap: () =>
                          _showFiltered(DocumentFilterDraft(anomaly: 0)),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildPanels(theme, l10n, overview, columns, spacing),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPanels(
    ThemeData theme,
    AppLocalizations l10n,
    DocumentOverview overview,
    int columns,
    double spacing,
  ) {
    final recent = _Panel(
      icon: LucideIcons.clock,
      title: l10n.recentModified,
      isEmpty: overview.recentDocuments.isEmpty,
      emptyText: l10n.noDocuments,
      itemCount: overview.recentDocuments.length,
      itemBuilder: (context, index) {
        final doc = overview.recentDocuments[index];
        return _RecentDocumentRow(
          document: doc,
          onTap: () => widget.onOpenDocument(doc),
        );
      },
    );
    final tags = _Panel(
      icon: LucideIcons.hash,
      title: l10n.commonTags,
      isEmpty: overview.topTags.isEmpty,
      emptyText: l10n.noTags,
      itemCount: overview.topTags.length,
      itemBuilder: (context, index) {
        final tag = overview.topTags[index];
        return _TagUsageRow(
          tag: tag,
          onTap: () => widget.onSelectTag(tag),
        );
      },
    );
    if (columns < 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          recent,
          SizedBox(height: spacing),
          tags,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: recent),
          SizedBox(width: spacing),
          Expanded(child: tags),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final int value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: BorderRadius.circular(theme.radiusLg),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.mutedForeground),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.icon,
    required this.title,
    required this.isEmpty,
    required this.emptyText,
    required this.itemCount,
    required this.itemBuilder,
  });

  final IconData icon;
  final String title;
  final bool isEmpty;
  final String emptyText;
  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: BorderRadius.circular(theme.radiusLg),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Row(
              children: [
                Icon(icon, size: 14, color: theme.colorScheme.mutedForeground),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.foreground,
                  ),
                ),
              ],
            ),
          ),
          if (isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text(
                emptyText,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            )
          else
            for (var i = 0; i < itemCount; i++) itemBuilder(context, i),
        ],
      ),
    );
  }
}

class _RecentDocumentRow extends StatelessWidget {
  const _RecentDocumentRow({required this.document, required this.onTap});

  final Document document;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final title = (document.title == null || document.title!.isEmpty)
        ? l10n.untitled
        : document.title!;
    final updatedAt = formatRelativeTime(
      document.updatedAt ?? document.createdAt,
      l10n,
    );
    final emoji = document.emoji;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Clickable(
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              if (emoji != null && emoji.isNotEmpty)
                Text(emoji, style: const TextStyle(fontSize: 14))
              else
                Icon(
                  document.kind == 1
                      ? LucideIcons.calendar_days
                      : LucideIcons.file_text,
                  size: 14,
                  color: theme.colorScheme.mutedForeground,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              if (updatedAt.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  updatedAt,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TagUsageRow extends StatelessWidget {
  const _TagUsageRow({required this.tag, required this.onTap});

  final TagUsage tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Clickable(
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      parseHexColor(tag.color) ??
                      theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tag.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${tag.docCount}',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const Color _checkupHealthyColor = Color(0xFF16A34A);
const Color _checkupWarningColor = Color(0xFFF59E0B);
const Color _checkupCriticalColor = Color(0xFFDC2626);

Color? _checkupValueColor(int value) {
  if (value >= 10) return _checkupCriticalColor;
  if (value > 3) return _checkupWarningColor;
  return null;
}

class _CheckupItemData {
  const _CheckupItemData({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final int value;
  final VoidCallback? onTap;
}

class _SpaceCheckupCard extends StatelessWidget {
  const _SpaceCheckupCard({
    required this.columns,
    required this.spacing,
    required this.title,
    required this.healthyLabel,
    required this.warningLabel,
    required this.criticalLabel,
    required this.refreshTooltip,
    required this.items,
    this.refreshing = false,
    this.onRefresh,
  });

  final int columns;
  final double spacing;
  final String title;
  final String healthyLabel;
  final String warningLabel;
  final String criticalLabel;
  final String refreshTooltip;
  final List<_CheckupItemData> items;
  final bool refreshing;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var warningCount = 0;
    var criticalCount = 0;
    for (final item in items) {
      if (item.value >= 10) {
        criticalCount++;
      } else if (item.value > 3) {
        warningCount++;
      }
    }
    final bool healthy = warningCount == 0 && criticalCount == 0;
    final bool critical =
        !healthy && (criticalCount >= 1 || warningCount >= 3);
    final IconData statusIcon;
    final Color statusColor;
    final String statusLabel;
    if (healthy) {
      statusIcon = LucideIcons.face_grinning;
      statusColor = _checkupHealthyColor;
      statusLabel = healthyLabel;
    } else if (critical) {
      statusIcon = LucideIcons.face_slightly_frowning;
      statusColor = _checkupCriticalColor;
      statusLabel = criticalLabel;
    } else {
      statusIcon = LucideIcons.face_neutral;
      statusColor = _checkupWarningColor;
      statusLabel = warningLabel;
    }
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      if (i > 0) rows.add(SizedBox(height: spacing));
      final count = items.length - i < columns ? items.length - i : columns;
      rows.add(
        Row(
          children: [
            for (var j = 0; j < columns; j++) ...[
              if (j > 0) SizedBox(width: spacing),
              Expanded(
                child: j < count
                    ? _CheckupItem(
                        icon: items[i + j].icon,
                        label: items[i + j].label,
                        value: items[i + j].value,
                        valueColor: _checkupValueColor(items[i + j].value),
                        onTap: items[i + j].onTap,
                      )
                    : const SizedBox(),
              ),
            ],
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: BorderRadius.circular(theme.radiusLg),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Row(
              children: [
                Icon(
                  LucideIcons.stethoscope,
                  size: 14,
                  color: theme.colorScheme.mutedForeground,
                ),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.foreground,
                  ),
                ),
                const Spacer(),
                Icon(statusIcon, size: 16, color: statusColor),
                const SizedBox(width: 4),
                Text(
                  statusLabel,
                  style: TextStyle(fontSize: 12, color: statusColor),
                ),
                Semantics(
                  label: refreshTooltip,
                  button: true,
                  child: IconButton.ghost(
                    onPressed: refreshing ? null : onRefresh,
                    size: ButtonSize.small,
                    icon: Icon(
                      refreshing ? LucideIcons.loader_circle : LucideIcons.rotate_cw,
                      size: 14,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: rows,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckupItem extends StatelessWidget {
  const _CheckupItem({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final int value;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(icon, size: 16, color: theme.colorScheme.mutedForeground),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
