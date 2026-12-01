library;

import 'package:quinco/src/l10n/app_localizations.dart';

String formatRelativeTime(String raw, AppLocalizations l10n) {
  if (raw.isEmpty) return '';
  final normalized = raw.contains('T') ? raw : raw.replaceFirst(' ', 'T');
  final parsed = DateTime.tryParse(normalized);
  if (parsed == null) return raw;
  final local = parsed.isUtc ? parsed.toLocal() : parsed;
  final diff = DateTime.now().difference(local);
  if (diff.inSeconds < 60) return l10n.justNow;
  if (diff.inMinutes < 60) return l10n.minutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.hoursAgo(diff.inHours);
  if (diff.inDays < 30) return l10n.daysAgo(diff.inDays);
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}
