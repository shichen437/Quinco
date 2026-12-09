import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/models/nav_destination.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

import 'workspace_actions_popover.dart';
import 'workspace_popover.dart';
import 'workspace_theme.dart';
import 'collapsible_section.dart';
import 'tag_colors.dart';
import 'tag_create_dialog.dart';

class Sidebar extends StatefulWidget {
  const Sidebar({
    super.key,
    required this.controller,
    required this.selected,
    required this.onSelect,
    this.loadFavorites,
    this.onOpenFavorite,
    this.loadTags,
    this.onSelectTag,
  });

  final AppController controller;

  final NavDestination selected;

  final ValueChanged<NavDestination> onSelect;

  final Future<List<Document>> Function(int? wid)? loadFavorites;

  final ValueChanged<Document>? onOpenFavorite;

  final Future<List<Tag>> Function(int? wid)? loadTags;

  final ValueChanged<Tag>? onSelectTag;

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  int _tagVersion = 0;
  int _favVersion = 0;

  @override
  void initState() {
    super.initState();
    Repositories.frb.document.favoritesRevision.addListener(
      _onFavoritesChanged,
    );
  }

  @override
  void dispose() {
    Repositories.frb.document.favoritesRevision.removeListener(
      _onFavoritesChanged,
    );
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (!mounted) return;
    setState(() => _favVersion++);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final selected = widget.selected;
    return WorkspaceColorBackground(
      colorId: controller.current?.color,
      brightness: theme.colorScheme.brightness,
      vertical: true,
      child: Container(
        width: 248,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WorkspaceButton(controller: controller),
            const SizedBox(height: 10),
            _NavRow(
              icon: LucideIcons.house,
              label: l10n.workbench,
              selected: selected == NavDestination.home,
              onTap: () => widget.onSelect(NavDestination.home),
            ),
            _NavRow(
              icon: LucideIcons.files,
              label: l10n.allDocuments,
              selected: selected == NavDestination.documents,
              onTap: () => widget.onSelect(NavDestination.documents),
            ),
            _NavRow(
              icon: LucideIcons.file_plus,
              label: l10n.newDocument,
              selected: selected == NavDestination.create,
              onTap: () => widget.onSelect(NavDestination.create),
            ),
            _NavRow(
              icon: LucideIcons.calendar_days,
              label: l10n.journals,
              selected: selected == NavDestination.journals,
              onTap: () => widget.onSelect(NavDestination.journals),
            ),
            _NavRow(
              icon: LucideIcons.waypoints,
              label: l10n.graph,
              selected: selected == NavDestination.graph,
              onTap: () => widget.onSelect(NavDestination.graph),
            ),
            const SizedBox(height: 10),
            _SidebarSection(
              title: l10n.favorites,
              refreshKey: (controller.current?.id, _favVersion),
              leadingIcon: LucideIcons.file_text,
              load: () async {
                final documents =
                    await (widget.loadFavorites ??
                        (int? wid) =>
                            Repositories.frb.document.favorites(wid: wid))(
                      controller.currentWorkspaceId,
                    );
                return [
                  for (final doc in documents)
                    _SectionItem(
                      doc.title?.isEmpty ?? true ? l10n.untitled : doc.title!,
                      icon: doc.kind == 1 ? LucideIcons.calendar_days : null,
                      onTap: widget.onOpenFavorite == null
                          ? null
                          : () => widget.onOpenFavorite!(doc),
                    ),
                ];
              },
            ),
            _SidebarSection(
              title: l10n.tags,
              refreshKey: (controller.current?.id, _tagVersion),
              leadingIcon: LucideIcons.hash,
              showTrailingOnHover: true,
              trailing: _TagAddButton(
                controller: controller,
                onCreated: () => setState(() => _tagVersion++),
              ),
              load: () async {
                final tags =
                    await (widget.loadTags ??
                        (int? wid) => Repositories.frb.tag.list(wid: wid))(
                      controller.currentWorkspaceId,
                    );
                return [
                  for (final tag in tags)
                    _SectionItem(
                      tag.name,
                      colorHex: tag.color,
                      onTap: widget.onSelectTag == null
                          ? null
                          : () => widget.onSelectTag!(tag),
                    ),
                ];
              },
            ),
            const Spacer(),
            _NavRow(
              icon: LucideIcons.trash,
              label: l10n.trash,
              selected: selected == NavDestination.trash,
              onTap: () => widget.onSelect(NavDestination.trash),
            ),
            _NavRow(
              icon: LucideIcons.settings,
              label: l10n.settings,
              selected: selected == NavDestination.settings,
              onTap: () => widget.onSelect(NavDestination.settings),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Semantics(
        selected: selected,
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
                Icon(icon, size: 16, color: theme.colorScheme.mutedForeground),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceButton extends StatelessWidget {
  const _WorkspaceButton({required this.controller});

  final AppController controller;

  void _showPopover(BuildContext context) {
    showDropdown<void>(
      context: context,
      anchorAlignment: Alignment.bottomCenter,
      alignment: Alignment.topCenter,
      builder: (context) => WorkspacePopover(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final current = controller.current;
    final emoji = current?.emoji;
    return Row(
      children: [
        Expanded(
          child: Clickable(
            onPressed: () => _showPopover(context),
            decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
              if (states.contains(WidgetState.hovered)) {
                return BoxDecoration(
                  color: theme.colorScheme.accent,
                  borderRadius: BorderRadius.circular(theme.radiusSm),
                );
              }
              return null;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Row(
                children: [
                  if (emoji != null && emoji.isNotEmpty)
                    Text(emoji, style: const TextStyle(fontSize: 14))
                  else
                    Icon(
                      LucideIcons.folder,
                      size: 15,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      current?.name ?? l10n.workspace,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Builder(
          builder: (buttonContext) => Clickable(
            key: const ValueKey('workspace-more'),
            onPressed: () =>
                showWorkspaceActionsPopover(buttonContext, controller),
            decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
              if (states.contains(WidgetState.hovered)) {
                return BoxDecoration(
                  color: theme.colorScheme.accent,
                  borderRadius: BorderRadius.circular(theme.radiusSm),
                );
              }
              return null;
            }),
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Icon(
                LucideIcons.ellipsis,
                size: 16,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TagAddButton extends StatelessWidget {
  const _TagAddButton({required this.controller, required this.onCreated});

  final AppController controller;

  final VoidCallback onCreated;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      key: const ValueKey('tag-add-button'),
      onPressed: () => showCreateTagDialog(
        context,
        wid: controller.currentWorkspaceId,
        onCreated: onCreated,
      ),
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: SizedBox(
        width: 20,
        height: 14,
        child: Center(
          child: Icon(
            LucideIcons.plus,
            size: 12,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _SidebarSection extends StatefulWidget {
  const _SidebarSection({
    required this.title,
    required this.leadingIcon,
    required this.load,
    this.refreshKey,
    this.trailing,
    this.showTrailingOnHover = false,
  });

  final String title;
  final IconData leadingIcon;
  final Future<List<_SectionItem>> Function() load;

  final Object? refreshKey;

  final Widget? trailing;

  final bool showTrailingOnHover;

  @override
  State<_SidebarSection> createState() => _SidebarSectionState();
}

class _SidebarSectionState extends State<_SidebarSection> {
  Future<List<_SectionItem>>? _future;

  @override
  void didUpdateWidget(covariant _SidebarSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) {
      _future = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CollapsibleSection(
      title: widget.title,
      refreshKey: widget.refreshKey,
      chevronLeading: false,
      trailing: widget.trailing,
      showTrailingOnHover: widget.showTrailingOnHover,
      contentBuilder: (context) => _buildContent(Theme.of(context)),
    );
  }

  Widget _buildContent(ThemeData theme) {
    final l10n = AppLocalizations.of(context);
    _future ??= widget.load();
    return FutureBuilder<List<_SectionItem>>(
      future: _future!,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.only(left: 32, bottom: 6),
            child: Text(
              l10n.loadFailed(describeError(snapshot.error ?? '', l10n)),
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.destructive,
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.only(left: 32, top: 4, bottom: 8),
            child: Text(
              l10n.loading,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          );
        }
        final items = snapshot.data ?? const <_SectionItem>[];
        if (items.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(left: 32, bottom: 6),
            child: Text(
              l10n.empty,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(left: 12, right: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in items) _buildItem(context, theme, item),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem(BuildContext context, ThemeData theme, _SectionItem item) {
    final colorHex = item.colorHex;
    final onTap = item.onTap;
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: Clickable(
        onPressed: onTap,
        enableFeedback: false,
        decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
          if (states.contains(WidgetState.hovered) && onTap != null) {
            return BoxDecoration(
              color: theme.colorScheme.accent.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(theme.radiusSm),
            );
          }
          return null;
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            children: [
              if (colorHex != null)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        parseHexColor(colorHex) ??
                        theme.colorScheme.mutedForeground,
                  ),
                )
              else
                Icon(
                  item.icon ?? widget.leadingIcon,
                  size: 12,
                  color: theme.colorScheme.mutedForeground,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionItem {
  const _SectionItem(this.label, {this.colorHex, this.icon, this.onTap});

  final String label;

  final String? colorHex;

  final IconData? icon;

  final VoidCallback? onTap;
}
