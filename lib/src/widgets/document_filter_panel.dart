import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import 'tag_colors.dart';

enum DateRangeKind {
  before,
  after,
  between,
  last3Days,
  last7Days,
  last15Days,
  thisWeek,
  thisMonth,
  thisQuarter,
  thisYear,
}

extension DateRangeKindX on DateRangeKind {
  bool get isPreset => index > DateRangeKind.between.index;
}

class DateRangeSelection {
  const DateRangeSelection({
    required this.kind,
    this.date,
    this.start,
    this.end,
  });

  final DateRangeKind kind;
  final DateTime? date;
  final DateTime? start;
  final DateTime? end;

  DateRangeSelection copyWith({
    DateRangeKind? kind,
    DateTime? date,
    DateTime? start,
    DateTime? end,
  }) => DateRangeSelection(
    kind: kind ?? this.kind,
    date: date ?? this.date,
    start: start ?? this.start,
    end: end ?? this.end,
  );
}

class DocumentFilterDraft {
  DocumentFilterDraft({
    this.kind = -1,
    this.anomaly = -1,
    this.titleKeyword = '',
    this.tag,
    this.favorite = -1,
    this.lock = -1,
    this.created,
    this.updated,
  });

  final int kind;
  final int anomaly;
  final String titleKeyword;
  final Tag? tag;
  final int favorite;
  final int lock;
  final DateRangeSelection? created;
  final DateRangeSelection? updated;

  bool get isActive =>
      kind >= 0 ||
      anomaly >= 0 ||
      titleKeyword.trim().isNotEmpty ||
      tag != null ||
      favorite >= 0 ||
      lock >= 0 ||
      created != null ||
      updated != null;

  int get activeCount {
    var count = 0;
    if (kind >= 0) count++;
    if (anomaly >= 0) count++;
    if (titleKeyword.trim().isNotEmpty) count++;
    if (tag != null) count++;
    if (favorite >= 0) count++;
    if (lock >= 0) count++;
    if (created != null) count++;
    if (updated != null) count++;
    return count;
  }

  DocumentFilterDraft copyWith({
    int? kind,
    int? anomaly,
    String? titleKeyword,
    Tag? tag,
    int? favorite,
    int? lock,
    DateRangeSelection? created,
    DateRangeSelection? updated,
    bool clearTag = false,
    bool clearCreated = false,
    bool clearUpdated = false,
  }) => DocumentFilterDraft(
    kind: kind ?? this.kind,
    anomaly: anomaly ?? this.anomaly,
    titleKeyword: titleKeyword ?? this.titleKeyword,
    tag: clearTag ? null : (tag ?? this.tag),
    favorite: favorite ?? this.favorite,
    lock: lock ?? this.lock,
    created: clearCreated ? null : (created ?? this.created),
    updated: clearUpdated ? null : (updated ?? this.updated),
  );

  DocumentFilter toFilter({int? tagId}) {
    final createdBounds = _boundsOf(created);
    final updatedBounds = _boundsOf(updated);
    final keyword = titleKeyword.trim();
    return DocumentFilter(
      kind: kind,
      anomaly: anomaly,
      titleKeyword: keyword.isEmpty ? null : keyword,
      tagId: tagId,
      favorite: favorite,
      lock: lock,
      createdAfter: createdBounds?.$1,
      createdBefore: createdBounds?.$2,
      updatedAfter: updatedBounds?.$1,
      updatedBefore: updatedBounds?.$2,
    );
  }

  static (String, String)? _boundsOf(DateRangeSelection? selection) {
    if (selection == null) return null;
    switch (selection.kind) {
      case DateRangeKind.before:
        final date = selection.date;
        if (date == null) return null;
        return ('', _dayEnd(date));
      case DateRangeKind.after:
        final date = selection.date;
        if (date == null) return null;
        return (_dayStart(date), '');
      case DateRangeKind.between:
        final start = selection.start;
        final end = selection.end;
        if (start == null && end == null) return null;
        return (
          start == null ? '' : _dayStart(start),
          end == null ? '' : _dayEnd(end),
        );
      case DateRangeKind.last3Days:
        return (_rollingDays(3), '');
      case DateRangeKind.last7Days:
        return (_rollingDays(7), '');
      case DateRangeKind.last15Days:
        return (_rollingDays(15), '');
      case DateRangeKind.thisWeek:
        final now = DateTime.now();
        return (_dayStart(now.subtract(Duration(days: now.weekday - 1))), '');
      case DateRangeKind.thisMonth:
        final now = DateTime.now();
        return (_dayStart(DateTime(now.year, now.month)), '');
      case DateRangeKind.thisQuarter:
        final now = DateTime.now();
        return (
          _dayStart(DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1)),
          '',
        );
      case DateRangeKind.thisYear:
        final now = DateTime.now();
        return (_dayStart(DateTime(now.year)), '');
    }
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _dayStart(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)} 00:00:00';

  static String _dayEnd(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)} 23:59:59';

  static String _rollingDays(int days) {
    final time = DateTime.now().subtract(Duration(days: days));
    return '${_dayStart(time).substring(0, 10)} '
        '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';
  }
}

class DocumentFilterPanel extends StatefulWidget {
  const DocumentFilterPanel({
    super.key,
    required this.wid,
    required this.onChanged,
    this.loadTags,
    this.initialValue,
    this.refreshKey,
    this.expanded = false,
    this.resetToken,
  });

  final int? wid;

  final ValueChanged<DocumentFilterDraft> onChanged;

  final Future<List<Tag>> Function(int? wid)? loadTags;

  final DocumentFilterDraft? initialValue;

  final Object? refreshKey;

  final bool expanded;

  final int? resetToken;

  @override
  State<DocumentFilterPanel> createState() => _DocumentFilterPanelState();
}

class _DocumentFilterPanelState extends State<DocumentFilterPanel> {
  static const double _gridSpacing = 12;
  static const Duration _keywordDebounce = Duration(milliseconds: 280);

  late DocumentFilterDraft _draft;

  final FrameSafeTextEditingController _titleController =
      FrameSafeTextEditingController();
  final FrameSafeTextEditingController _tagController =
      FrameSafeTextEditingController();

  Timer? _debounce;

  List<Tag>? _tags;
  bool _tagsLoading = false;
  bool _tagsLoaded = false;
  String? _tagError;

  BuildContext? _tagFieldContext;
  BuildContext? _tagOverlayContext;
  String _tagMenuQuery = '';

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  @override
  void initState() {
    super.initState();
    _draft = widget.initialValue ?? DocumentFilterDraft();
    _titleController.text = _draft.titleKeyword;
    _titleController.addListener(_scheduleKeywordEmit);
    _tagController.addListener(_onTagQueryChanged);
    _loadTags();
  }

  @override
  void didUpdateWidget(covariant DocumentFilterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resetToken != null && widget.resetToken != oldWidget.resetToken) {
      _reset();
    }
  }

  @override
  void dispose() {
    final overlay = _tagOverlayContext;
    if (overlay != null && overlay.mounted) {
      closeOverlay(overlay);
    }
    _tagOverlayContext = null;
    _debounce?.cancel();
    _titleController.removeListener(_scheduleKeywordEmit);
    _tagController.removeListener(_onTagQueryChanged);
    _titleController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(_draft);

  void _update(DocumentFilterDraft draft) {
    setState(() => _draft = draft);
    _emit();
  }

  void _reset() {
    _debounce?.cancel();
    _titleController.text = '';
    _tagController.clear();
    final reset = DocumentFilterDraft();
    setState(() => _draft = reset);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged(reset);
    });
  }

  void _scheduleKeywordEmit() {
    _debounce?.cancel();
    _debounce = Timer(_keywordDebounce, () {
      if (!mounted) return;
      final text = _titleController.text;
      if (text == _draft.titleKeyword) return;
      setState(() => _draft = _draft.copyWith(titleKeyword: text));
      _emit();
    });
  }

  Future<void> _loadTags() async {
    if (_tagsLoading || _tagsLoaded) return;
    _tagsLoading = true;
    _tagError = null;
    try {
      final tags = await (widget.loadTags ??
          (int? wid) => Repositories.frb.tag.list(wid: wid))(widget.wid);
      if (!mounted) return;
      setState(() {
        _tags = tags;
        _tagsLoaded = true;
        _tagsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _tagError = _l10n.loadFailed(describeError(e, _l10n));
        _tagsLoading = false;
      });
    }
  }

  void _onTagQueryChanged() {
    final text = _tagController.text.trim();
    if (text.isNotEmpty) {
      final tags = _tags;
      if (tags != null) {
        Tag? matched;
        for (final tag in tags) {
          if (tag.name == text) {
            matched = tag;
            break;
          }
        }
        if (matched != null && _draft.tag?.id != matched.id) {
          _tagController.clear();
          _closeTagMenu();
          _update(_draft.copyWith(tag: matched));
          return;
        }
      }
    }
    setState(() {});
    final candidates = _tagCandidates;
    if (candidates.isEmpty) {
      _closeTagMenu();
    } else {
      _openTagMenu(text, candidates);
    }
  }

  List<Tag> get _tagCandidates {
    final tags = _tags;
    if (tags == null) return const [];
    final query = _tagController.text.trim().toLowerCase();
    final matched = tags.where((tag) {
      return query.isEmpty || tag.name.toLowerCase().contains(query);
    }).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return matched.take(15).toList();
  }

  void _openTagMenu(String query, List<Tag> candidates) {
    if (query == _tagMenuQuery) return;
    final trigger = _tagFieldContext;
    if (trigger == null || !trigger.mounted) return;
    _closeTagMenu();
    _tagMenuQuery = query;
    final theme = Theme.of(context);
    showOverlay<void>(
      trigger,
      PopoverConfiguration(
        anchor: ContextAnchor(trigger),
        alignment: Alignment.topCenter,
        offset: const Offset(0, 4),
        widthConstraint: PopoverConstraint.anchorFixedSize,
        margin: EdgeInsets.zero,
        follow: false,
        overlayBarrier: OverlayBarrier(
          padding: const EdgeInsets.symmetric(vertical: 4),
          borderRadius: BorderRadius.circular(theme.radiusLg),
        ),
      ),
      adaptive: false,
      builder: (context) {
        _tagOverlayContext = context;
        return _TagSuggestionMenu(tags: candidates, onSelected: _selectTag);
      },
    );
  }

  void _closeTagMenu() {
    _tagMenuQuery = '';
    final overlay = _tagOverlayContext;
    if (overlay != null && overlay.mounted) {
      closeOverlay(overlay);
    }
    _tagOverlayContext = null;
  }

  void _selectTag(Tag tag) {
    _closeTagMenu();
    _tagController.clear();
    _update(_draft.copyWith(tag: tag));
  }

  @override
  Widget build(BuildContext context) {
    return Collapsible(
      isExpanded: widget.expanded,
      children: [
        CollapsibleContent(
          child: KeyedSubtree(
            key: ValueKey(widget.refreshKey),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
              child: Builder(builder: _buildContent),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        _buildGrid(context),
      ],
    );
  }

  Widget _buildGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _row([
                (1, _typeField()),
                (1, _anomalyField()),
                (1, _favoriteField()),
                (1, _lockField()),
                (1, _titleField()),
              ]),
              const SizedBox(height: _gridSpacing),
              _row([
                (1, _tagField()),
                (2, _createdField()),
                (2, _updatedField()),
              ]),
            ],
          );
        }
        if (width >= 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _row([(1, _typeField()), (1, _anomalyField())]),
              const SizedBox(height: _gridSpacing),
              _row([(1, _favoriteField()), (1, _lockField())]),
              const SizedBox(height: _gridSpacing),
              _row([(1, _titleField()), (1, _tagField())]),
              const SizedBox(height: _gridSpacing),
              _row([(1, _createdField()), (1, _updatedField())]),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _typeField(),
            const SizedBox(height: _gridSpacing),
            _anomalyField(),
            const SizedBox(height: _gridSpacing),
            _favoriteField(),
            const SizedBox(height: _gridSpacing),
            _lockField(),
            const SizedBox(height: _gridSpacing),
            _titleField(),
            const SizedBox(height: _gridSpacing),
            _tagField(),
            const SizedBox(height: _gridSpacing),
            _createdField(),
            const SizedBox(height: _gridSpacing),
            _updatedField(),
          ],
        );
      },
    );
  }

  Widget _row(List<(int, Widget)> cells) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < cells.length; i++) ...[
          if (i > 0) const SizedBox(width: _gridSpacing),
          Expanded(flex: cells[i].$1, child: cells[i].$2),
        ],
      ],
    );
  }

  Widget _labeled(String label, Widget child) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _dropdown<T>({
    required T value,
    required List<(T, String)> options,
    required ValueChanged<T> onChanged,
  }) {
    final label = options.firstWhere((option) => option.$1 == value).$2;
    return Builder(
      builder: (triggerContext) {
        final theme = Theme.of(triggerContext);
        return Clickable(
          onPressed: () =>
              _openDropdown<T>(triggerContext, value, options, onChanged),
          decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
            final hovered = states.contains(WidgetState.hovered);
            return BoxDecoration(
              color: hovered
                  ? theme.colorScheme.accent.withValues(alpha: 0.6)
                  : theme.colorScheme.background,
              borderRadius: BorderRadius.circular(theme.radiusSm),
              border: Border.all(color: theme.colorScheme.border),
            );
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.foreground,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  LucideIcons.chevron_down,
                  size: 14,
                  color: theme.colorScheme.mutedForeground,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDropdown<T>(
    BuildContext context,
    T value,
    List<(T, String)> options,
    ValueChanged<T> onChanged,
  ) {
    final theme = Theme.of(context);
    showOverlay<void>(
      context,
      PopoverConfiguration(
        anchor: ContextAnchor(context),
        alignment: Alignment.topCenter,
        offset: const Offset(0, 4),
        widthConstraint: PopoverConstraint.anchorFixedSize,
        margin: EdgeInsets.zero,
        follow: false,
        overlayBarrier: OverlayBarrier(
          padding: const EdgeInsets.symmetric(vertical: 4),
          borderRadius: BorderRadius.circular(theme.radiusLg),
        ),
      ),
      adaptive: false,
      builder: (context) => _DropdownMenu<T>(
        value: value,
        options: options,
        onChanged: onChanged,
      ),
    );
  }

  Widget _typeField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterType,
      _dropdown<int>(
        value: _draft.kind,
        options: [
          (-1, l10n.filterAll),
          (0, l10n.filterDocument),
          (1, l10n.filterJournal),
        ],
        onChanged: (value) => _update(_draft.copyWith(kind: value)),
      ),
    );
  }

  Widget _anomalyField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterAnomaly,
      _dropdown<int>(
        value: _draft.anomaly,
        options: [
          (-1, l10n.filterAll),
          (0, l10n.filterUntitled),
          (1, l10n.filterNoContent),
        ],
        onChanged: (value) => _update(_draft.copyWith(anomaly: value)),
      ),
    );
  }

  Widget _favoriteField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterFavorite,
      _dropdown<int>(
        value: _draft.favorite,
        options: [
          (-1, l10n.filterAll),
          (1, l10n.filterFavorited),
          (0, l10n.filterNotFavorited),
        ],
        onChanged: (value) => _update(_draft.copyWith(favorite: value)),
      ),
    );
  }

  Widget _lockField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterLock,
      _dropdown<int>(
        value: _draft.lock,
        options: [
          (-1, l10n.filterAll),
          (1, l10n.filterLocked),
          (0, l10n.filterNotLocked),
        ],
        onChanged: (value) => _update(_draft.copyWith(lock: value)),
      ),
    );
  }

  Widget _titleField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterTitle,
      TextField(
        controller: _titleController,
        placeholder: Text(l10n.filterTitleHint),
      ),
    );
  }

  Widget _tagField() {
    final l10n = AppLocalizations.of(context);
    final selected = _draft.tag;
    return _labeled(
      l10n.filterTag,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selected != null)
            _TagChip(
              tag: selected,
              onClear: () => _update(_draft.copyWith(clearTag: true)),
            )
          else
            Builder(
              builder: (fieldContext) {
                _tagFieldContext = fieldContext;
                return TextField(
                  controller: _tagController,
                  placeholder: Text(l10n.filterTagHint),
                  onTap: _loadTags,
                );
              },
            ),
          if (_tagError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _tagError!,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.destructive,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _createdField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterCreated,
      _dateControl(
        selection: _draft.created,
        onChanged: (value) => _update(
          value == null
              ? _draft.copyWith(clearCreated: true)
              : _draft.copyWith(created: value),
        ),
      ),
    );
  }

  Widget _updatedField() {
    final l10n = AppLocalizations.of(context);
    return _labeled(
      l10n.filterUpdated,
      _dateControl(
        selection: _draft.updated,
        onChanged: (value) => _update(
          value == null
              ? _draft.copyWith(clearUpdated: true)
              : _draft.copyWith(updated: value),
        ),
      ),
    );
  }

  Widget _dateControl({
    required DateRangeSelection? selection,
    required ValueChanged<DateRangeSelection?> onChanged,
  }) {
    final l10n = AppLocalizations.of(context);
    final presetKinds = DateRangeKind.values.where((kind) => kind.isPreset);
    final currentKind = selection?.kind;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dropdown<DateRangeKind?>(
          value: currentKind,
          options: [
            (null, l10n.filterAll),
            (DateRangeKind.before, l10n.filterDateBefore),
            (DateRangeKind.after, l10n.filterDateAfter),
            (DateRangeKind.between, l10n.filterDateBetween),
            for (final kind in presetKinds) (kind, _presetLabel(kind)),
          ],
          onChanged: (kind) {
            if (kind == null) {
              onChanged(null);
              return;
            }
            onChanged(DateRangeSelection(kind: kind));
          },
        ),
        if (currentKind != null && !currentKind.isPreset) ...[
          const SizedBox(height: 6),
          if (currentKind == DateRangeKind.between)
            Row(
              children: [
                Expanded(
                  child: _datePicker(
                    value: selection!.start,
                    placeholder: l10n.filterStartDate,
                    onChanged: (value) =>
                        onChanged(selection.copyWith(start: value)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _datePicker(
                    value: selection.end,
                    placeholder: l10n.filterEndDate,
                    onChanged: (value) => onChanged(selection.copyWith(end: value)),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: _datePicker(
                value: selection!.date,
                placeholder: l10n.filterPickDate,
                onChanged: (value) => onChanged(selection.copyWith(date: value)),
              ),
            ),
        ],
      ],
    );
  }

  String _presetLabel(DateRangeKind kind) {
    final l10n = AppLocalizations.of(context);
    return switch (kind) {
      DateRangeKind.last3Days => l10n.filterLast3Days,
      DateRangeKind.last7Days => l10n.filterLast7Days,
      DateRangeKind.last15Days => l10n.filterLast15Days,
      DateRangeKind.thisWeek => l10n.filterThisWeek,
      DateRangeKind.thisMonth => l10n.filterThisMonth,
      DateRangeKind.thisQuarter => l10n.filterThisQuarter,
      DateRangeKind.thisYear => l10n.filterThisYear,
      _ => '',
    };
  }

  Widget _datePicker({
    required DateTime? value,
    required String placeholder,
    required ValueChanged<DateTime?> onChanged,
  }) {
    return DatePicker(
      value: value,
      onChanged: onChanged,
      placeholder: Text(placeholder),
      theme: const DatePickerTheme(mode: PromptMode.popover),
    );
  }
}

class _DropdownMenu<T> extends StatelessWidget {
  const _DropdownMenu({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (option, label) in options)
            _DropdownMenuItem(
              label: label,
              selected: option == value,
              onPressed: () {
                onChanged(option);
                closeOverlay(context);
              },
            ),
        ],
      ),
    );
  }
}

class _DropdownMenuItem extends StatelessWidget {
  const _DropdownMenuItem({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onPressed,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (selected) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 14,
              child: selected
                  ? Icon(
                      LucideIcons.check,
                      size: 13,
                      color: theme.colorScheme.foreground,
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: selected
                    ? theme.colorScheme.foreground
                    : theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.tag, required this.onClear});

  final Tag tag;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 32,
      padding: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.accent.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(theme.radiusSm),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: parseHexColor(tag.color) ?? theme.colorScheme.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              tag.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Button.ghost(
            onPressed: onClear,
            style: const ButtonStyle.ghost(size: ButtonSize.small),
            child: const Icon(LucideIcons.x, size: 12),
          ),
        ],
      ),
    );
  }
}

class _TagSuggestionMenu extends StatelessWidget {
  const _TagSuggestionMenu({required this.tags, required this.onSelected});

  final List<Tag> tags;
  final ValueChanged<Tag> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: 320 * theme.scaling),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final tag in tags)
                Clickable(
                  onPressed: () => onSelected(tag),
                  enableFeedback: false,
                  decoration: WidgetStateProperty.resolveWith<Decoration?>((
                    states,
                  ) {
                    if (states.contains(WidgetState.hovered)) {
                      return BoxDecoration(
                        color: theme.colorScheme.accent.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(theme.radiusSm),
                      );
                    }
                    return null;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: parseHexColor(tag.color) ??
                                theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tag.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.foreground,
                            ),
                          ),
                        ),
                      ],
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
