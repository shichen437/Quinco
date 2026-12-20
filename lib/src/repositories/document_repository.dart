import 'package:flutter/foundation.dart';
import 'package:quinco/src/backend/quinco_backend.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/graph.dart';
import 'package:quinco/src/rust/domain/space_checkup.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/app_paths.dart';
import 'package:quinco/src/services/image_src_codec.dart';

class DocumentRepository {
  DocumentRepository(this._backend);

  final QuincoBackend _backend;

  final ValueNotifier<int> favoritesRevision = ValueNotifier<int>(0);

  Future<List<Document>> list({int? wid}) => _guard(
        () => _backend.documentList(wid: wid),
        action: '加载文档列表',
      );

  Future<DocumentPage> listPage({
    int? wid,
    required int offset,
    required int limit,
  }) => _guard(
        () => _backend.documentListPage(wid: wid, offset: offset, limit: limit),
        action: '加载文档分页',
      );

  Future<DocumentPage> filterPage({
    int? wid,
    required DocumentFilter filter,
    required int offset,
    required int limit,
  }) => _guard(
        () => _backend.documentFilterPage(
          wid: wid,
          filter: filter,
          offset: offset,
          limit: limit,
        ),
        action: '筛选文档分页',
      );

  Future<DocumentOverview> overview({int? wid}) => _guard(
        () => _backend.documentOverview(wid: wid),
        action: '加载工作台数据',
      );

  Future<SpaceCheckupStats> spaceCheckup({int? wid}) => _guard(
        () => _backend.spaceCheckup(wid: wid),
        action: '加载空间体检数据',
      );

  Future<List<Document>> search({
    int? wid,
    String query = '',
    int limit = 8,
    int pageSize = 50,
    int maxPages = 20,
    int offset = 0,
  }) async {
    final keyword = query.trim().toLowerCase();
    final results = <Document>[];
    final seen = <String>{};
    var cursor = offset;
    for (var page = 0; page < maxPages; page++) {
      final data = await listPage(wid: wid, offset: cursor, limit: pageSize);
      for (final doc in data.items) {
        if (!seen.add(doc.id)) continue;
        if (keyword.isNotEmpty &&
            !(doc.title ?? '').toLowerCase().contains(keyword)) {
          continue;
        }
        results.add(doc);
        if (results.length >= limit) return results;
      }
      cursor += data.items.length;
      if (data.items.length < pageSize || cursor >= data.total) break;
    }
    return results;
  }

  Future<Document> init({
    int? wid,
    String? title,
    String? emoji,
    String? content,
  }) => _guard(
        () => _backend.documentInit(
          wid: wid,
          title: title,
          emoji: emoji,
          content: content,
        ),
        action: '新建文档',
      );

  Future<List<Document>> journals({int? wid}) => _guard(
        () => _backend.journalList(wid: wid),
        action: '加载每日记录',
      );

  Future<Document> createJournal({int? wid, required String date}) => _guard(
        () => _backend.journalCreate(wid: wid, date: date),
        action: '新建日记',
      );

  Future<Document> get(String id) =>
      _guard(() => _backend.documentGet(id: id), action: '读取文档');

  Future<List<Tag>> tags(String id) => _guard(
        () => _backend.documentTags(id: id),
        action: '加载文档标签',
      );

  Future<Tag> addTag({
    required String id,
    required String name,
    String? color,
  }) => _guard(
        () => _backend.documentAddTag(id: id, name: name, color: color),
        action: '添加标签',
      );

  Future<void> removeTag({required String id, required int tagId}) => _guard(
        () => _backend.documentRemoveTag(id: id, tagId: tagId),
        action: '移除标签',
      );

  Future<GraphData> graph({int? wid}) => _guard(
        () => _backend.documentGraph(wid: wid),
        action: '加载关系图谱',
      );

  Future<List<Document>> backlinks(String id) => _guard(
        () => _backend.documentBacklinks(id: id),
        action: '加载反向链接',
      );

  Future<DocumentContent> content(String id) => _guard(() async {
        final result = await _backend.documentGetContent(id: id);
        final dataDir = appDataDirSync;
        final content =
            dataDir == null || result.content == null || result.content!.isEmpty
            ? result.content
            : expandImageSrcs(result.content!, dataDir);
        return DocumentContent(
          docId: result.docId,
          content: content,
          plainText: result.plainText,
        );
      }, action: '读取文档内容');

  Future<void> setContent({
    required String id,
    required String content,
    String? plainText,
  }) => _guard(
        () {
          final dataDir = appDataDirSync;
          final encoded =
              dataDir == null ? content : compressImageSrcs(content, dataDir);
          return _backend.documentSetContent(
            id: id,
            content: encoded,
            plainText: plainText,
          );
        },
        action: '保存文档内容',
      );

  Future<void> setTitle({required String id, String? title}) => _guard(
        () => _backend.documentSetTitle(id: id, title: title),
        action: '修改标题',
      );

  Future<void> setEmoji({required String id, String? emoji}) => _guard(
        () => _backend.documentSetEmoji(id: id, emoji: emoji),
        action: '修改文档图标',
      );

  Future<List<Document>> favorites({int? wid}) => _guard(
        () => _backend.documentFavorites(wid: wid),
        action: '加载收藏',
      );

  Future<void> setFavorite({required String id, required bool favorite}) async {
    await _guard(
      () => _backend.documentSetFavorite(id: id, favorite: favorite),
      action: favorite ? '收藏文档' : '取消收藏',
    );
    favoritesRevision.value += 1;
  }

  Future<void> setLock({required String id, required bool lock}) => _guard(
        () => _backend.documentSetLock(id: id, lock: lock),
        action: lock ? '锁定文档' : '解锁文档',
      );

  Future<void> moveToTrash(String id) => _guard(
        () => _backend.documentMoveToTrash(id: id),
        action: '移至回收站',
      );

  Future<List<Document>> trashList({int? wid}) => _guard(
        () => _backend.documentTrashList(wid: wid),
        action: '加载回收站',
      );

  Future<DocumentPage> trashPage({
    int? wid,
    required int offset,
    required int limit,
  }) => _guard(
        () => _backend.documentTrashPage(wid: wid, offset: offset, limit: limit),
        action: '加载回收站分页',
      );

  Future<void> emptyTrash({int? wid}) => _guard(
        () => _backend.documentEmptyTrash(wid: wid),
        action: '清空回收站',
      );

  Future<void> restore(String id) => _guard(
        () => _backend.documentRestore(id: id),
        action: '还原文档',
      );

  Future<void> delete(String id) => _guard(
        () => _backend.documentDelete(id: id),
        action: '彻底删除文档',
      );


  Future<int> archiveHistoryDue() => _guard(
        _backend.documentHistoryArchiveDue,
        action: '自动存档',
      );

  Future<List<DocumentVersion>> historyList(String docId) => _guard(
        () => _backend.documentHistoryList(id: docId),
        action: '读取历史版本',
      );

  Future<String> historyContent(int versionId) async {
    final result = await _guard(
      () => _backend.documentHistoryContent(versionId: versionId),
      action: '读取历史版本内容',
    );
    return result.content;
  }

  Future<void> setHistoryPinned({
    required int versionId,
    required bool pinned,
  }) =>
      _guard(
        () => _backend.documentHistorySetPinned(
          versionId: versionId,
          pinned: pinned,
        ),
        action: pinned ? '固定历史版本' : '取消固定历史版本',
      );

  Future<void> restoreHistory({required int versionId}) => _guard(
        () => _backend.documentHistoryRestore(versionId: versionId),
        action: '恢复历史版本',
      );

  Future<T> _guard<T>(Future<T> Function() actionCall, {required String action}) async {
    try {
      return await actionCall();
    } catch (e, st) {
      log.error(action, tag: 'DocumentRepository', error: e, stackTrace: st);
      throw AppException(describeError(e), cause: e);
    }
  }
}
