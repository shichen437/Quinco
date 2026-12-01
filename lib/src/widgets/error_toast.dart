import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

void showErrorToast(
  BuildContext context,
  String message, {
  Duration showDuration = const Duration(seconds: 3),
}) {
  showToast(
    context: context,
    builder: (context, overlay) => _ErrorToastCard(message: message),
    showDuration: showDuration,
  );
}

class _ErrorToastCard extends StatelessWidget {
  const _ErrorToastCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.circle_x,
            size: 15,
            color: theme.colorScheme.destructive,
          ),
          const SizedBox(width: 8),
          Text(message, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
