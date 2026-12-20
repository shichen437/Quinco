import 'package:quinco/src/rust/api/documents.dart' as frb;
import 'package:quinco/src/rust/api/settings.dart' as frb;
import 'package:quinco/src/rust/api/space_checkup.dart' as frb;
import 'package:quinco/src/rust/api/tags.dart' as frb;
import 'package:quinco/src/rust/api/workspace.dart' as frb;
import 'package:quinco/src/rust/common/settings.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/graph.dart';
import 'package:quinco/src/rust/domain/space_checkup.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/rust/domain/workspace.dart';

abstract class QuincoBackend {
  Future<List<Document>> documentList({int? wid});
  Future<DocumentPage> documentListPage({
    int? wid,
    required int offset,
    required int limit,
  });
  Future<DocumentPage> documentFilterPage({
    int? wid,
    required DocumentFilter filter,
    required int offset,
    required int limit,
  });
  Future<DocumentOverview> documentOverview({int? wid});

  Future<SpaceCheckupStats> spaceCheckup({int? wid});
  Future<Document> documentInit({
    int? wid,
    String? title,
    String? emoji,
    String? content,
  });
  Future<List<Document>> journalList({int? wid});
  Future<Document> journalCreate({int? wid, required String date});
  Future<Document> documentGet({required String id});
  Future<List<Tag>> documentTags({required String id});
  Future<Tag> documentAddTag({
    required String id,
    required String name,
    String? color,
  });
  Future<void> documentRemoveTag({required String id, required int tagId});
  Future<GraphData> documentGraph({int? wid});
  Future<List<Document>> documentBacklinks({required String id});
  Future<DocumentContent> documentGetContent({required String id});
  Future<void> documentSetContent({
    required String id,
    required String content,
    String? plainText,
  });
  Future<void> documentSetTitle({required String id, String? title});
  Future<void> documentSetEmoji({required String id, String? emoji});
  Future<List<Document>> documentFavorites({int? wid});
  Future<void> documentSetFavorite({required String id, required bool favorite});
  Future<void> documentSetLock({required String id, required bool lock});
  Future<void> documentMoveToTrash({required String id});
  Future<List<Document>> documentTrashList({int? wid});
  Future<DocumentPage> documentTrashPage({
    int? wid,
    required int offset,
    required int limit,
  });
  Future<void> documentEmptyTrash({int? wid});
  Future<void> documentRestore({required String id});
  Future<void> documentDelete({required String id});

  Future<int> documentHistoryArchiveDue();
  Future<List<DocumentVersion>> documentHistoryList({required String id});
  Future<DocumentVersionContent> documentHistoryContent({
    required int versionId,
  });
  Future<void> documentHistorySetPinned({
    required int versionId,
    required bool pinned,
  });
  Future<void> documentHistoryRestore({required int versionId});

  Future<Tag> tagCreate({int? wid, required String name, String? color});
  Future<List<Tag>> tagList({int? wid});
  Future<void> tagDelete({required int id});
  Future<void> tagUpdate({required int id, String? name, String? color});
  Future<List<Document>> tagDocuments({required int id});

  Future<List<Workspace>> workspaceList();
  Future<Workspace> workspaceGet({required int id});
  Future<Workspace> workspaceCreate({required String name});
  Future<void> workspaceRename({required int id, required String name});
  Future<void> workspaceSetColor({required int id, String? color});
  Future<void> workspaceSetEmoji({required int id, String? emoji});
  Future<void> workspaceSwitch({required int id});
  Future<void> workspaceReset({required int id});
  Future<void> workspaceDelete({required int id});

  Future<AppSettings> settingsLoad();
  Future<AppSettings> settingsSetTheme({required AppTheme theme});
}

class FrbQuincoBackend implements QuincoBackend {
  const FrbQuincoBackend();

  @override
  Future<List<Document>> documentList({int? wid}) =>
      frb.documentList(wid: wid);

  @override
  Future<DocumentPage> documentListPage({
    int? wid,
    required int offset,
    required int limit,
  }) =>
      frb.documentListPage(wid: wid, offset: offset, limit: limit);

  @override
  Future<DocumentPage> documentFilterPage({
    int? wid,
    required DocumentFilter filter,
    required int offset,
    required int limit,
  }) =>
      frb.documentFilterPage(
        wid: wid,
        filter: filter,
        offset: offset,
        limit: limit,
      );

  @override
  Future<DocumentOverview> documentOverview({int? wid}) =>
      frb.documentOverview(wid: wid);

  @override
  Future<SpaceCheckupStats> spaceCheckup({int? wid}) =>
      frb.spaceCheckup(wid: wid);

  @override
  Future<Document> documentInit({
    int? wid,
    String? title,
    String? emoji,
    String? content,
  }) =>
      frb.documentInit(wid: wid, title: title, emoji: emoji, content: content);

  @override
  Future<List<Document>> journalList({int? wid}) => frb.journalList(wid: wid);

  @override
  Future<Document> journalCreate({int? wid, required String date}) =>
      frb.journalCreate(wid: wid, date: date);

  @override
  Future<Document> documentGet({required String id}) => frb.documentGet(id: id);

  @override
  Future<List<Tag>> documentTags({required String id}) =>
      frb.documentTags(id: id);

  @override
  Future<Tag> documentAddTag({
    required String id,
    required String name,
    String? color,
  }) =>
      frb.documentAddTag(id: id, name: name, color: color);

  @override
  Future<void> documentRemoveTag({required String id, required int tagId}) =>
      frb.documentRemoveTag(id: id, tagId: tagId);

  @override
  Future<GraphData> documentGraph({int? wid}) => frb.documentGraph(wid: wid);

  @override
  Future<List<Document>> documentBacklinks({required String id}) =>
      frb.documentBacklinks(id: id);

  @override
  Future<DocumentContent> documentGetContent({required String id}) =>
      frb.documentGetContent(id: id);

  @override
  Future<void> documentSetContent({
    required String id,
    required String content,
    String? plainText,
  }) =>
      frb.documentSetContent(id: id, content: content, plainText: plainText);

  @override
  Future<void> documentSetTitle({required String id, String? title}) =>
      frb.documentSetTitle(id: id, title: title);

  @override
  Future<void> documentSetEmoji({required String id, String? emoji}) =>
      frb.documentSetEmoji(id: id, emoji: emoji);

  @override
  Future<List<Document>> documentFavorites({int? wid}) =>
      frb.documentFavorites(wid: wid);

  @override
  Future<void> documentSetFavorite({
    required String id,
    required bool favorite,
  }) =>
      frb.documentSetFavorite(id: id, favorite: favorite);

  @override
  Future<void> documentSetLock({required String id, required bool lock}) =>
      frb.documentSetLock(id: id, lock: lock);

  @override
  Future<void> documentMoveToTrash({required String id}) =>
      frb.documentMoveToTrash(id: id);

  @override
  Future<List<Document>> documentTrashList({int? wid}) =>
      frb.documentTrashList(wid: wid);

  @override
  Future<DocumentPage> documentTrashPage({
    int? wid,
    required int offset,
    required int limit,
  }) =>
      frb.documentTrashPage(wid: wid, offset: offset, limit: limit);

  @override
  Future<void> documentEmptyTrash({int? wid}) => frb.documentEmptyTrash(wid: wid);

  @override
  Future<void> documentRestore({required String id}) =>
      frb.documentRestore(id: id);

  @override
  Future<void> documentDelete({required String id}) => frb.documentDelete(id: id);

  @override
  Future<int> documentHistoryArchiveDue() => frb.documentHistoryArchiveDue();

  @override
  Future<List<DocumentVersion>> documentHistoryList({required String id}) =>
      frb.documentHistoryList(id: id);

  @override
  Future<DocumentVersionContent> documentHistoryContent({
    required int versionId,
  }) => frb.documentHistoryContent(versionId: versionId);

  @override
  Future<void> documentHistorySetPinned({
    required int versionId,
    required bool pinned,
  }) => frb.documentHistorySetPinned(versionId: versionId, pinned: pinned);

  @override
  Future<void> documentHistoryRestore({required int versionId}) =>
      frb.documentHistoryRestore(versionId: versionId);

  @override
  Future<Tag> tagCreate({int? wid, required String name, String? color}) =>
      frb.tagCreate(wid: wid, name: name, color: color);

  @override
  Future<List<Tag>> tagList({int? wid}) => frb.tagList(wid: wid);

  @override
  Future<void> tagDelete({required int id}) => frb.tagDelete(id: id);

  @override
  Future<void> tagUpdate({required int id, String? name, String? color}) =>
      frb.tagUpdate(id: id, name: name, color: color);

  @override
  Future<List<Document>> tagDocuments({required int id}) =>
      frb.tagDocuments(id: id);

  @override
  Future<List<Workspace>> workspaceList() => frb.workspaceList();

  @override
  Future<Workspace> workspaceGet({required int id}) =>
      frb.workspaceGet(id: id);

  @override
  Future<Workspace> workspaceCreate({required String name}) =>
      frb.workspaceCreate(name: name);

  @override
  Future<void> workspaceRename({required int id, required String name}) =>
      frb.workspaceRename(id: id, name: name);

  @override
  Future<void> workspaceSetColor({required int id, String? color}) =>
      frb.workspaceSetColor(id: id, color: color);

  @override
  Future<void> workspaceSetEmoji({required int id, String? emoji}) =>
      frb.workspaceSetEmoji(id: id, emoji: emoji);

  @override
  Future<void> workspaceSwitch({required int id}) => frb.workspaceSwitch(id: id);

  @override
  Future<void> workspaceReset({required int id}) => frb.workspaceReset(id: id);

  @override
  Future<void> workspaceDelete({required int id}) => frb.workspaceDelete(id: id);

  @override
  Future<AppSettings> settingsLoad() => frb.settingsLoad();

  @override
  Future<AppSettings> settingsSetTheme({required AppTheme theme}) =>
      frb.settingsSetTheme(theme: theme);
}
