import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class BacklinksSection extends StatefulWidget {
  const BacklinksSection({super.key, required this.docId, this.repository});

  final String docId;

  final DocumentRepository? repository;

  @override
  State<BacklinksSection> createState() => _BacklinksSectionState();
}

class _BacklinksSectionState extends State<BacklinksSection> {
  late final DocumentRepository _repository =
      widget.repository ?? Repositories.frb.document;

  late final Future<List<Document>> _backlinks = _repository.backlinks(
    widget.docId,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<Document>>(
      future: _backlinks,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(
            l10n.loadFailed(describeError(snapshot.error ?? '', l10n)),
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.destructive,
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return Text(
            l10n.loading,
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.mutedForeground,
            ),
          );
        }
        final items = snapshot.data ?? const <Document>[];
        if (items.isEmpty) {
          return Text(
            l10n.noBacklinks,
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.mutedForeground,
            ),
          );
        }
        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final doc in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: doc.emoji != null && doc.emoji!.isNotEmpty
                              ? Text(
                                  doc.emoji!,
                                  style: const TextStyle(fontSize: 14),
                                )
                              : Icon(
                                  LucideIcons.file_text,
                                  size: 14,
                                  color: theme.colorScheme.mutedForeground,
                                ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            (doc.title?.isEmpty ?? true)
                                ? l10n.untitled
                                : doc.title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          doc.updatedAt ?? doc.createdAt,
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
