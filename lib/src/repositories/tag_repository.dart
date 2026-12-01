import 'package:quinco/src/backend/quinco_backend.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/services/app_logger.dart';

class TagRepository {
  TagRepository(this._backend);

  final QuincoBackend _backend;

  Future<Tag> create({int? wid, required String name, String? color}) =>
      _guard(
        () => _backend.tagCreate(wid: wid, name: name, color: color),
        action: '创建标签',
      );

  Future<List<Tag>> list({int? wid}) => _guard(
        () => _backend.tagList(wid: wid),
        action: '加载标签',
      );

  Future<void> delete(int id) => _guard(
        () => _backend.tagDelete(id: id),
        action: '删除标签',
      );

  Future<void> update({required int id, String? name, String? color}) => _guard(
        () => _backend.tagUpdate(id: id, name: name, color: color),
        action: '更新标签',
      );

  Future<List<Document>> documents(int id) => _guard(
        () => _backend.tagDocuments(id: id),
        action: '加载标签下的文档',
      );

  Future<T> _guard<T>(Future<T> Function() actionCall, {required String action}) async {
    try {
      return await actionCall();
    } catch (e, st) {
      log.error(action, tag: 'TagRepository', error: e, stackTrace: st);
      throw AppException(describeError(e), cause: e);
    }
  }
}
