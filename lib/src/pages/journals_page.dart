import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../widgets/error_toast.dart';
import 'document_editor_page.dart';

class JournalsPage extends StatefulWidget {
  const JournalsPage({
    super.key,
    required this.wid,
    required this.editorDocument,
    required this.onOpenJournal,
    required this.onCloseEditor,
    required this.onTitleChanged,
    this.onOpenDocument,
    this.loadJournals,
  });

  final int? wid;

  final Document? editorDocument;

  final ValueChanged<Document> onOpenJournal;

  final VoidCallback onCloseEditor;

  final ValueChanged<String> onTitleChanged;

  final void Function(String docId)? onOpenDocument;

  final Future<List<Document>> Function(int? wid)? loadJournals;

  @override
  State<JournalsPage> createState() => _JournalsPageState();
}

class _JournalsPageState extends State<JournalsPage> {
  static const double _cellExtent = 46;
  static const double _cellHeight = 60;

  final ScrollController _scrollController = ScrollController();

  DateTime _month = DateTime.now();
  late DateTime _selectedDay = _dateOnly(DateTime.now());

  Future<List<Document>>? _journalsFuture;
  List<Document> _journals = const [];

  bool _creating = false;
  bool _autoOpened = false;

  @override
  void initState() {
    super.initState();
    _reload();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant JournalsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid) {
      _selectedDay = _dateOnly(DateTime.now());
      _month = DateTime(_selectedDay.year, _selectedDay.month);
      _autoOpened = false;
      _reload();
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
      return;
    }
    if (oldWidget.editorDocument?.id != widget.editorDocument?.id) {
      _reload();
      final parsed = _parseDateKey(widget.editorDocument?.title);
      if (parsed != null) {
        setState(() {
          _selectedDay = parsed;
          _month = DateTime(parsed.year, parsed.month);
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
      }
    }
  }

  DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

  DateTime? _parseDateKey(String? key) {
    if (key == null) return null;
    return DateTime.tryParse(key);
  }

  String _dateKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  void _reload() {
    final future = (widget.loadJournals ??
            (int? wid) => Repositories.frb.document.journals(wid: wid))(
        widget.wid,
      );
    _journalsFuture = future;
    future.then(
      (journals) {
        if (mounted) setState(() => _journals = journals);
      },
      onError: (Object _) {
        if (mounted) setState(() => _journals = const []);
      },
    );
  }

  void _scrollToSelected() {
    final controller = _scrollController;
    if (!controller.hasClients) return;
    final index = _selectedDay.day - 1;
    final target =
        index * _cellExtent -
        (controller.position.viewportDimension / 2 - _cellExtent / 2);
    controller.jumpTo(target.clamp(0.0, controller.position.maxScrollExtent));
  }

  void _selectDay(DateTime day) {
    setState(() => _selectedDay = _dateOnly(day));
    _openForSelectedDay();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  void _openForSelectedDay() {
    final journal = _journalFor(_selectedDay);
    if (journal != null) {
      widget.onOpenJournal(journal);
    } else if (widget.editorDocument != null) {
      widget.onCloseEditor();
    }
  }

  Document? _journalFor(DateTime day) {
    final key = _dateKey(day);
    for (final journal in _journals) {
      if (journal.title == key) return journal;
    }
    return null;
  }

  void _changeMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  void _goToday() {
    final today = _dateOnly(DateTime.now());
    setState(() {
      _selectedDay = today;
      _month = DateTime(today.year, today.month);
    });
    _openForSelectedDay();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  Future<void> _createJournal(DateTime day) async {
    if (_creating) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _creating = true);
    try {
      final journal = await Repositories.frb.document.createJournal(
        wid: widget.wid,
        date: _dateKey(day),
      );
      if (!mounted) return;
      widget.onOpenJournal(journal);
    } catch (e, st) {
      log.error('新建日记', tag: 'JournalsPage', error: e, stackTrace: st);
      if (!mounted) return;
      showErrorToast(context, l10n.createJournalFailed(describeError(e, l10n)));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _maybeAutoOpenToday(List<Document> journals) {
    if (_autoOpened || widget.editorDocument != null) return;
    final today = _dateOnly(DateTime.now());
    if (!_isSameDay(_selectedDay, today)) return;
    for (final journal in journals) {
      if (journal.title == _dateKey(today)) {
        _autoOpened = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || widget.editorDocument != null) return;
          widget.onOpenJournal(journal);
        });
        return;
      }
    }
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _buildCalendar(context, theme, l10n),
        Divider(height: 1, color: theme.colorScheme.border),
        Expanded(child: _buildBody(context, theme, l10n)),
      ],
    );
  }

  Widget _buildCalendar(BuildContext context, ThemeData theme, AppLocalizations l10n) {
    final days = _daysOfMonth(_month);
    final monthLabel = _monthLabel(_month, l10n);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                monthLabel,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Button.ghost(
                onPressed: _goToday,
                child: Text(l10n.today, style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 6),
              _IconButton(
                icon: LucideIcons.chevron_left,
                tooltip: l10n.previousMonth,
                onPressed: () => _changeMonth(-1),
              ),
              _IconButton(
                icon: LucideIcons.chevron_right,
                tooltip: l10n.nextMonth,
                onPressed: () => _changeMonth(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: _cellHeight,
            child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              itemCount: days.length,
              itemExtent: _cellExtent,
              itemBuilder: (context, index) {
                final day = days[index];
                return _DayCell(
                  day: day,
                  selected: _isSameDay(day, _selectedDay),
                  today: _isSameDay(day, DateTime.now()),
                  onTap: () => _selectDay(day),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<DateTime> _daysOfMonth(DateTime month) {
    final first = DateTime(month.year, month.month);
    final next = DateTime(month.year, month.month + 1);
    final count = next.difference(first).inDays;
    return [
      for (var i = 0; i < count; i++)
        DateTime(first.year, first.month, first.day + i),
    ];
  }

  String _monthLabel(DateTime month, AppLocalizations l10n) {
    if (l10n.locale.languageCode.toLowerCase().startsWith('zh')) {
      return '${month.year}年${month.month}月';
    }
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${names[month.month - 1]} ${month.year}';
  }

  Widget _buildBody(BuildContext context, ThemeData theme, AppLocalizations l10n) {
    final editor = widget.editorDocument;
    if (editor != null) {
      return DocumentEditorPage(
        key: ValueKey('journal-editor-${editor.id}'),
        document: editor,
        onTitleChanged: widget.onTitleChanged,
        onOpenDocument: widget.onOpenDocument,
      );
    }
    return FutureBuilder<List<Document>>(
      future: _journalsFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              l10n.loadFailed(describeError(snapshot.error ?? '', l10n)),
              style: TextStyle(fontSize: 13, color: theme.colorScheme.destructive),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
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
        final journals = snapshot.data ?? const <Document>[];
        _maybeAutoOpenToday(journals);
        final journal = _journalFor(_selectedDay);
        if (journal != null) {
          return DocumentEditorPage(
            key: ValueKey('journal-editor-${journal.id}'),
            document: journal,
            onTitleChanged: widget.onTitleChanged,
            onOpenDocument: widget.onOpenDocument,
          );
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.calendar_days,
                size: 40,
                color: theme.colorScheme.mutedForeground.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                _dateKey(_selectedDay),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.noJournalForDay,
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(height: 16),
              Button.primary(
                onPressed: _creating ? null : () => _createJournal(_selectedDay),
                child: Text(l10n.newJournal),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.today,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final zh = l10n.locale.languageCode.toLowerCase().startsWith('zh');
    final weekdays = zh
        ? const ['一', '二', '三', '四', '五', '六', '日']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final weekdayLabel = weekdays[(day.weekday - 1) % 7];
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: selected ? theme.colorScheme.primary : null,
            borderRadius: BorderRadius.circular(theme.radiusMd),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekdayLabel,
                style: TextStyle(
                  fontSize: 11,
                  color: selected
                      ? theme.colorScheme.primaryForeground
                      : theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: today && !selected
                      ? Border.all(color: theme.colorScheme.primary)
                      : null,
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected
                        ? theme.colorScheme.primaryForeground
                        : theme.colorScheme.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      tooltip: (context) => TooltipContainer(
        child: Text(tooltip, style: const TextStyle(fontSize: 12)),
      ),
      child: Clickable(
        onPressed: onPressed,
        enableFeedback: false,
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
          width: 26,
          height: 26,
          child: Center(
            child: Icon(icon, size: 15, color: theme.colorScheme.mutedForeground),
          ),
        ),
      ),
    );
  }
}
