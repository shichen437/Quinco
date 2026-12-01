import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class CollapsibleSection extends StatefulWidget {
  const CollapsibleSection({
    super.key,
    required this.title,
    required this.contentBuilder,
    this.chevronLeading = true,
    this.titlePadding = const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    this.contentPadding = EdgeInsets.zero,
    this.refreshKey,
    this.trailing,
    this.showTrailingOnHover = false,
  });

  final String title;

  final WidgetBuilder contentBuilder;

  final bool chevronLeading;

  final EdgeInsetsGeometry titlePadding;

  final EdgeInsetsGeometry contentPadding;

  final Object? refreshKey;

  final Widget? trailing;

  final bool showTrailingOnHover;

  @override
  State<CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<CollapsibleSection> {
  bool _expanded = false;
  bool _contentCreated = false;

  bool _titleHovered = false;

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
      if (_expanded) _contentCreated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MouseRegion(
          onEnter: (_) => setState(() => _titleHovered = true),
          onExit: (_) => setState(() => _titleHovered = false),
          child: Clickable(
            onPressed: _toggle,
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
              padding: widget.titlePadding,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.chevronLeading) ...[
                          Icon(
                            _expanded
                                ? LucideIcons.chevron_down
                                : LucideIcons.chevron_right,
                            size: 14,
                            color: theme.colorScheme.mutedForeground,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.mutedForeground,
                            ),
                          ),
                        ),
                        if (!widget.chevronLeading) ...[
                          const SizedBox(width: 4),
                          Icon(
                            _expanded
                                ? LucideIcons.chevron_down
                                : LucideIcons.chevron_right,
                            size: 14,
                            color: theme.colorScheme.mutedForeground,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.trailing != null) ...[
                    const SizedBox(width: 4),
                    if (widget.showTrailingOnHover)
                      IgnorePointer(
                        ignoring: !_titleHovered,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 120),
                          opacity: _titleHovered ? 1 : 0,
                          child: widget.trailing,
                        ),
                      )
                    else
                      widget.trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
        if (_contentCreated)
          Collapsible(
            isExpanded: _expanded,
            children: [
              CollapsibleContent(
                child: KeyedSubtree(
                  key: ValueKey(widget.refreshKey),
                  child: Padding(
                    padding: widget.contentPadding,
                    child: Builder(builder: widget.contentBuilder),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
