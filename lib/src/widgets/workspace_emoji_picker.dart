import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

class WorkspaceEmojiPickerPanel extends StatelessWidget {
  const WorkspaceEmojiPickerPanel({
    super.key,
    required this.onSelected,
    this.actionLabel,
    this.onAction,
  });

  final ValueChanged<String> onSelected;

  final String? actionLabel;

  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Localizations(
      locale: const Locale('zh'),
      delegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      child: Container(
        width: 372,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.popover,
          borderRadius: BorderRadius.circular(theme.radiusMd),
          border: Border.all(color: theme.colorScheme.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 312,
              child: EmojiPicker(
                onEmojiSelected: (category, emoji) => onSelected(emoji.emoji),
                config: Config(
                  height: 312,
                  categoryViewConfig: CategoryViewConfig(
                    backgroundColor: Colors.transparent,
                    indicatorColor: theme.colorScheme.primary,
                    iconColor: theme.colorScheme.mutedForeground,
                    iconColorSelected: theme.colorScheme.primary,
                    initCategory: Category.SMILEYS,
                    recentTabBehavior: RecentTabBehavior.NONE,
                  ),
                  emojiViewConfig: const EmojiViewConfig(
                    backgroundColor: Colors.transparent,
                    columns: 8,
                    emojiSizeMax: 26,
                    buttonMode: ButtonMode.NONE,
                  ),
                  bottomActionBarConfig: const BottomActionBarConfig(
                    enabled: false,
                    showBackspaceButton: false,
                    backgroundColor: Colors.transparent,
                  ),
                ),
              ),
            ),
            if (actionLabel != null)
              Align(
                alignment: Alignment.centerRight,
                child: Button.ghost(
                  onPressed: onAction,
                  child: Text(actionLabel!).textSmall().muted(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
