import 'package:flutter/material.dart';

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

export 'app_localizations_en.dart';
export 'app_localizations_zh.dart';

abstract class AppLocalizations {
  const AppLocalizations(this.locale, this._values);

  final Locale locale;

  final Map<String, String> _values;

  static const List<Locale> supportedLocales = <Locale>[
    Locale('zh'),
    Locale('zh', 'CN'),
    Locale('en'),
  ];

  static const Locale defaultLocale = Locale('zh');

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations? instance;

  static AppLocalizations of(BuildContext context) {
    final value = Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(
      value != null,
      'AppLocalizations 未注入 Widget 树，请在 localizationsDelegates 中注册',
    );
    return value ?? instance ?? const AppLocalizationsZh();
  }

  static Locale editorLocaleFor(Locale locale) =>
      locale.languageCode.toLowerCase().startsWith('zh')
      ? const Locale('zh', 'CN')
      : locale;

  factory AppLocalizations.fromLocale(Locale locale) {
    final languageCode = locale.languageCode.toLowerCase();
    if (languageCode.startsWith('zh')) return const AppLocalizationsZh();
    if (languageCode.startsWith('en')) return const AppLocalizationsEn();
    return const AppLocalizationsZh();
  }

  String operator [](String key) => _values[key] ?? key;

  String _format(String key, Map<String, Object> params) {
    var text = _values[key] ?? key;
    for (final entry in params.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return text;
  }


  String get appName => this['appName'];

  String get untitled => this['untitled'];

  String get unnamed => this['unnamed'];

  String get documents => this['documents'];

  String get tags => this['tags'];

  String get trash => this['trash'];

  String get graph => this['graph'];

  String get journals => this['journals'];

  String get newJournal => this['newJournal'];

  String get today => this['today'];

  String get previousMonth => this['previousMonth'];

  String get nextMonth => this['nextMonth'];

  String get noJournalForDay => this['noJournalForDay'];

  String get settings => this['settings'];

  String get general => this['general'];

  String get shortcuts => this['shortcuts'];

  String get shortcutsDescription => this['shortcutsDescription'];

  String get shortcutWorkbench => this['shortcutWorkbench'];

  String get shortcutAllDocuments => this['shortcutAllDocuments'];

  String get shortcutNewDocument => this['shortcutNewDocument'];

  String get shortcutSearchPanel => this['shortcutSearchPanel'];

  String get shortcutGraph => this['shortcutGraph'];

  String get shortcutJournals => this['shortcutJournals'];

  String get shortcutToggleSidebar => this['shortcutToggleSidebar'];

  String get shortcutToggleSettings => this['shortcutToggleSettings'];

  String get shortcutBack => this['shortcutBack'];

  String get shortcutForward => this['shortcutForward'];

  String get shortcutsGeneralGroup => this['shortcutsGeneralGroup'];

  String get shortcutsPageGroup => this['shortcutsPageGroup'];

  String get shortcutInsertReference => this['shortcutInsertReference'];

  String get shortcutBold => this['shortcutBold'];

  String get shortcutItalic => this['shortcutItalic'];

  String get shortcutUnderline => this['shortcutUnderline'];

  String get shortcutStrikethrough => this['shortcutStrikethrough'];

  String get shortcutUndo => this['shortcutUndo'];

  String get shortcutRedo => this['shortcutRedo'];

  String get storage => this['storage'];

  String get data => this['data'];

  String get about => this['about'];

  String get allDocuments => this['allDocuments'];

  String get workbench => this['workbench'];

  String get totalDocuments => this['totalDocuments'];

  String get spaceCheckup => this['spaceCheckup'];

  String get orphanDocuments => this['orphanDocuments'];

  String get orphanTags => this['orphanTags'];

  String get emptyDocuments => this['emptyDocuments'];

  String get untitledDocuments => this['untitledDocuments'];

  String get spaceCheckupHealthy => this['spaceCheckupHealthy'];

  String get spaceCheckupWarning => this['spaceCheckupWarning'];

  String get spaceCheckupCritical => this['spaceCheckupCritical'];

  String get spaceCheckupRefresh => this['spaceCheckupRefresh'];

  String get newIn7Days => this['newIn7Days'];

  String get recentModified => this['recentModified'];

  String get commonTags => this['commonTags'];

  String get allTags => this['allTags'];

  String get favorites => this['favorites'];

  String get newDocument => this['newDocument'];

  String get newTag => this['newTag'];

  String get editTag => this['editTag'];
  String get deleteTag => this['deleteTag'];

  String get create => this['create'];

  String get save => this['save'];

  String get cancel => this['cancel'];

  String get confirm => this['confirm'];

  String get delete => this['delete'];

  String get restore => this['restore'];

  String get deleteForever => this['deleteForever'];

  String get emptyTrash => this['emptyTrash'];

  String get moveToTrash => this['moveToTrash'];

  String get loading => this['loading'];

  String get searching => this['searching'];

  String get creating => this['creating'];

  String get processing => this['processing'];

  String get reading => this['reading'];

  String get loadMore => this['loadMore'];
  String get loadErrorShort => this['loadErrorShort'];

  String get moreActions => this['moreActions'];

  String get name => this['name'];

  String get color => this['color'];

  String get theme => this['theme'];

  String get language => this['language'];

  String get workspace => this['workspace'];

  String get current => this['current'];

  String get reset => this['reset'];

  String get deleted => this['deleted'];

  String get documentDeleted => this['documentDeleted'];

  String get favorite => this['favorite'];

  String get unfavorite => this['unfavorite'];

  String get lock => this['lock'];

  String get unlock => this['unlock'];

  String get lockedBanner => this['lockedBanner'];

  String get viewInfo => this['viewInfo'];

  String get metadata => this['metadata'];

  String get backlinks => this['backlinks'];

  String get historyVersions => this['historyVersions'];

  String get historyEmpty => this['historyEmpty'];

  String get historyPin => this['historyPin'];

  String get historyUnpin => this['historyUnpin'];

  String get historyPreview => this['historyPreview'];

  String get historyPreviewTitle => this['historyPreviewTitle'];

  String get historyRestoreTitle => this['historyRestoreTitle'];

  String get historyPinnedBadge => this['historyPinnedBadge'];

  String get historyRestoreConfirmMessage => this['historyRestoreConfirmMessage'];

  String get historyRestoreSuccess => this['historyRestoreSuccess'];

  String get historyEmptyContent => this['historyEmptyContent'];

  String get createdAt => this['createdAt'];

  String get updatedAt => this['updatedAt'];

  String get renameAction => this['renameAction'];

  String get actionCreateWorkspace => this['actionCreateWorkspace'];

  String get actionRenameWorkspace => this['actionRenameWorkspace'];

  String get actionChangeColor => this['actionChangeColor'];

  String get actionChangeIcon => this['actionChangeIcon'];

  String get actionResetWorkspace => this['actionResetWorkspace'];

  String get actionDeleteWorkspace => this['actionDeleteWorkspace'];

  String get changeColor => this['changeColor'];

  String get changeIcon => this['changeIcon'];

  String get notImplemented => this['notImplemented'];

  String get empty => this['empty'];

  String get noDocuments => this['noDocuments'];

  String get noTags => this['noTags'];

  String get noWorkspaces => this['noWorkspaces'];

  String get noBacklinks => this['noBacklinks'];

  String get noMatchDocuments => this['noMatchDocuments'];

  String get filter => this['filter'];

  String get filterReset => this['filterReset'];

  String get filterType => this['filterType'];

  String get filterAll => this['filterAll'];

  String get filterJournal => this['filterJournal'];

  String get filterDocument => this['filterDocument'];

  String get filterAnomaly => this['filterAnomaly'];

  String get filterUntitled => this['filterUntitled'];

  String get filterNoContent => this['filterNoContent'];

  String get filterTitle => this['filterTitle'];

  String get filterTitleHint => this['filterTitleHint'];

  String get filterTag => this['filterTag'];

  String get filterTagHint => this['filterTagHint'];

  String get filterFavorite => this['filterFavorite'];

  String get filterFavorited => this['filterFavorited'];

  String get filterNotFavorited => this['filterNotFavorited'];

  String get filterLock => this['filterLock'];

  String get filterLocked => this['filterLocked'];

  String get filterNotLocked => this['filterNotLocked'];

  String get filterCreated => this['filterCreated'];

  String get filterUpdated => this['filterUpdated'];

  String get filterDateBefore => this['filterDateBefore'];

  String get filterDateAfter => this['filterDateAfter'];

  String get filterDateBetween => this['filterDateBetween'];

  String get filterLast3Days => this['filterLast3Days'];

  String get filterLast7Days => this['filterLast7Days'];

  String get filterLast15Days => this['filterLast15Days'];

  String get filterThisWeek => this['filterThisWeek'];

  String get filterThisMonth => this['filterThisMonth'];

  String get filterThisQuarter => this['filterThisQuarter'];

  String get filterThisYear => this['filterThisYear'];

  String get filterStartDate => this['filterStartDate'];

  String get filterEndDate => this['filterEndDate'];

  String get filterPickDate => this['filterPickDate'];

  String get slashGroupBasic => this['slashGroupBasic'];

  String get slashGroupList => this['slashGroupList'];

  String get slashGroupEmbed => this['slashGroupEmbed'];

  String get slashGroupOther => this['slashGroupOther'];

  String get slashMenuNoResults => this['slashMenuNoResults'];

  String get noAddableTags => this['noAddableTags'];
  String get noDocumentsInTag => this['noDocumentsInTag'];
  String get noMatchTags => this['noMatchTags'];
  String get clearAction => this['clearAction'];

  String get trashEmpty => this['trashEmpty'];

  String get colorTheme => this['colorTheme'];

  String get searchLanguage => this['searchLanguage'];

  String get searchDocuments => this['searchDocuments'];

  String get searchOrCreateTag => this['searchOrCreateTag'];

  String get commands => this['commands'];

  String get plainText => this['plainText'];

  String get codePlaceholder => this['codePlaceholder'];

  String get codeBlockName => this['codeBlockName'];

  String get mathHint => this['mathHint'];

  String get mathPreview => this['mathPreview'];

  String get mathBlockName => this['mathBlockName'];

  String get mathKeyboardHint => this['mathKeyboardHint'];

  String get deleteSelectedBlock => this['deleteSelectedBlock'];

  String get insertParagraphAfterCode => this['insertParagraphAfterCode'];

  String get indentInCode => this['indentInCode'];

  String get outdentInCode => this['outdentInCode'];

  String get noEmoji => this['noEmoji'];

  String get appNameDescription => this['appNameDescription'];
  String get colorDefault => this['colorDefault'];
  String get colorGray => this['colorGray'];
  String get colorRed => this['colorRed'];
  String get colorOrange => this['colorOrange'];
  String get colorYellow => this['colorYellow'];
  String get colorGreen => this['colorGreen'];
  String get colorCyan => this['colorCyan'];
  String get colorBlue => this['colorBlue'];
  String get colorPurple => this['colorPurple'];
  String get colorPink => this['colorPink'];
  String get colorBrown => this['colorBrown'];


  String get justNow => this['justNow'];

  String greeting(int hour) {
    final key = hour < 6
        ? 'greetingDawn'
        : hour < 12
        ? 'greetingMorning'
        : hour < 14
        ? 'greetingNoon'
        : hour < 18
        ? 'greetingAfternoon'
        : 'greetingEvening';
    return this[key];
  }

  String minutesAgo(int minutes) => _format('minutesAgo', {'count': minutes});

  String hoursAgo(int hours) => _format('hoursAgo', {'count': hours});

  String daysAgo(int days) => _format('daysAgo', {'count': days});

  String totalCount(int count) => _format('totalCount', {'count': count});

  String pageIndicator(int page, int total) =>
      _format('pageIndicator', {'page': page, 'total': total});

  String graphStats(int docs, int refs) =>
      _format('graphStats', {'docs': docs, 'refs': refs});

  String graphStatsDetailed(int docs, int refs) =>
      _format('graphStatsDetailed', {'docs': docs, 'refs': refs});

  String actionFailed(String action) =>
      _format('actionFailed', {'action': action});

  String loadFailed(String error) => _format('loadFailed', {'error': error});

  String failedWith(String action, String error) =>
      _format('failedWith', {'action': action, 'error': error});

  String createDocumentFailed(String error) =>
      _format('createDocumentFailed', {'error': error});

  String createJournalFailed(String error) =>
      _format('createJournalFailed', {'error': error});

  String get tagNameEmpty => this['tagNameEmpty'];

  String favoriteFailed(String error) =>
      _format('favoriteFailed', {'error': error});

  String associateFailed(String error) =>
      _format('associateFailed', {'error': error});

  String lockFailed(String error) => _format('lockFailed', {'error': error});

  String unlockFailed(String error) =>
      _format('unlockFailed', {'error': error});

  String createFailed(String error) =>
      _format('createFailed', {'error': error});

  String updateFailed(String error) =>
      _format('updateFailed', {'error': error});

  String removeTagFailed(String error) =>
      _format('removeTagFailed', {'error': error});

  String saveContentFailed() => this['saveContentFailed'];

  String contentLoadFailed() => this['contentLoadFailed'];

  String get loadingContent => this['loadingContent'];

  String moveToTrashMessage(String title) =>
      _format('moveToTrashMessage', {'title': title});

  String restoreMessage(String title) =>
      _format('restoreMessage', {'title': title});

  String deleteForeverMessage(String title) =>
      _format('deleteForeverMessage', {'title': title});

  String emptyTrashMessage() => this['emptyTrashMessage'];

  String deleteTagMessage(String name) =>
      _format('deleteTagMessage', {'name': name});

  String resetWorkspaceMessage(String name) =>
      _format('resetWorkspaceMessage', {'name': name});

  String deleteWorkspaceMessage(String name) =>
      _format('deleteWorkspaceMessage', {'name': name});

  String createTagWith(String keyword) =>
      _format('createTagWith', {'keyword': keyword});

  String createDocumentWith(String title) =>
      _format('createDocumentWith', {'title': title});

  String readFailedRefresh() => this['readFailedRefresh'];

  String currentWorkspaceUndeletable() => this['currentWorkspaceUndeletable'];

  String cannotDeleteCurrentWorkspace() => this['cannotDeleteCurrentWorkspace'];


  String get errorOperationFailed => this['errorOperationFailed'];

  String get errorContentNotFound => this['errorContentNotFound'];

  String get errorDuplicateName => this['errorDuplicateName'];

  String get errorInvalidInput => this['errorInvalidInput'];

  String get errorStorageIO => this['errorStorageIO'];

  String get errorSettingsSave => this['errorSettingsSave'];

  String get errorNoWorkspace => this['errorNoWorkspace'];

  String get errorParseRaw => this['errorParseRaw'];

  String get loadSettingsFailed => this['loadSettingsFailed'];

  String get saveSettingsFailed => this['saveSettingsFailed'];

  String get loadWorkspacesFailed => this['loadWorkspacesFailed'];

  String get switchWorkspaceFailed => this['switchWorkspaceFailed'];


  String get themeDescription => this['themeDescription'];

  String get languageDescription => this['languageDescription'];

  String get followSystem => this['followSystem'];

  String get lightMode => this['lightMode'];

  String get darkMode => this['darkMode'];

  String get chinese => this['chinese'];

  String get english => this['english'];

  String get appDataDir => this['appDataDir'];

  String get appDataDirDescription => this['appDataDirDescription'];

  String get storageUsage => this['storageUsage'];

  String get storageUsageDescription => this['storageUsageDescription'];

  String get workspaceDangerDescription => this['workspaceDangerDescription'];

  String get resetWorkspaceTitle => this['resetWorkspaceTitle'];

  String get deleteWorkspaceTitle => this['deleteWorkspaceTitle'];

  String get backup => this['backup'];

  String get backupDescription => this['backupDescription'];

  String get createBackup => this['createBackup'];

  String get dataRestore => this['dataRestore'];

  String get dataRestoreDescription => this['dataRestoreDescription'];

  String get chooseBackupFile => this['chooseBackupFile'];

  String get backupDirectory => this['backupDirectory'];

  String get backupDirectoryDescription => this['backupDirectoryDescription'];

  String get chooseDirectory => this['chooseDirectory'];

  String get resetBackupDirectory => this['resetBackupDirectory'];

  String get backupSuccess => this['backupSuccess'];

  String get restoreSuccess => this['restoreSuccess'];

  String get backupFailed => this['backupFailed'];

  String get restoreFailed => this['restoreFailed'];

  String get invalidBackupFile => this['invalidBackupFile'];

  String get restoreConfirmTitle => this['restoreConfirmTitle'];

  String get restoreConfirmMessage => this['restoreConfirmMessage'];

  String get restoreConfirmAction => this['restoreConfirmAction'];

  String get appDescription => this['appDescription'];

  String get checkUpdate => this['checkUpdate'];

  String get checkingUpdate => this['checkingUpdate'];

  String get upToDate => this['upToDate'];

  String get feedbackBeforeLink => this['feedbackBeforeLink'];

  String get feedbackMiddle => this['feedbackMiddle'];

  String get feedbackShare => this['feedbackShare'];

  String get feedbackAfter => this['feedbackAfter'];

  String get bootstrapFailed => this['bootstrapFailed'];

  String get bootstrapHint => this['bootstrapHint'];

  String get restoreAutoBackupFailed => this['restoreAutoBackupFailed'];
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
    (supported) => supported.languageCode == locale.languageCode,
  );

  @override
  Future<AppLocalizations> load(Locale locale) async {
    final value = AppLocalizations.fromLocale(locale);
    AppLocalizations.instance = value;
    return value;
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
