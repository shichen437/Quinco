import 'package:quinco/src/backend/quinco_backend.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/rust/domain/workspace.dart';
import 'package:quinco/src/services/app_logger.dart';

class WorkspaceRepository {
  WorkspaceRepository(this._backend);

  final QuincoBackend _backend;

  Future<List<Workspace>> list() =>
      _guard(() => _backend.workspaceList(), action: '加载工作空间');

  Future<Workspace> get(int id) =>
      _guard(() => _backend.workspaceGet(id: id), action: '读取工作空间');

  Future<Workspace> create(String name) => _guard(
        () => _backend.workspaceCreate(name: name),
        action: '新建工作空间',
      );

  Future<void> rename({required int id, required String name}) => _guard(
        () => _backend.workspaceRename(id: id, name: name),
        action: '重命名工作空间',
      );

  Future<void> setColor({required int id, String? color}) => _guard(
        () => _backend.workspaceSetColor(id: id, color: color),
        action: '修改工作空间颜色',
      );

  Future<void> setEmoji({required int id, String? emoji}) => _guard(
        () => _backend.workspaceSetEmoji(id: id, emoji: emoji),
        action: '修改工作空间图标',
      );

  Future<void> switchTo(int id) => _guard(
        () => _backend.workspaceSwitch(id: id),
        action: '切换工作空间',
      );

  Future<void> reset(int id) => _guard(
        () => _backend.workspaceReset(id: id),
        action: '重置工作空间',
      );

  Future<void> delete(int id) => _guard(
        () => _backend.workspaceDelete(id: id),
        action: '删除工作空间',
      );

  Future<T> _guard<T>(Future<T> Function() actionCall, {required String action}) async {
    try {
      return await actionCall();
    } catch (e, st) {
      log.error(action, tag: 'WorkspaceRepository', error: e, stackTrace: st);
      throw AppException(describeError(e), cause: e);
    }
  }
}
