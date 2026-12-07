import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/utils/formatters.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../widgets/tag_colors.dart';

class MainPage extends StatefulWidget {
  const MainPage({
    super.key,
    required this.wid,
    required this.onOpenDocument,
    required this.onSelectTag,
    this.onShowAllDocuments,
    this.onShowTrash,
    this.loadOverview,
  });

  final int? wid;

  final ValueChanged<Document> onOpenDocument;

  final ValueChanged<TagUsage> onSelectTag;

  final VoidCallback? onShowAllDocuments;

  final VoidCallback? onShowTrash;

  final Future<DocumentOverview> Function(int? wid)? loadOverview;

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  DocumentOverview? _overview;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MainPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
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
  }

  Future<DocumentOverview> _defaultLoadOverview(int? wid) =>
      Repositories.frb.document.overview(wid: wid);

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
                    ),
                    _StatCard(
                      width: statWidth,
                      icon: LucideIcons.star,
                      label: l10n.favorites,
                      value: overview.favoriteTotal,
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
                  LucideIcons.file_text,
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
