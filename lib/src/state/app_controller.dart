import 'package:flutter/foundation.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/repositories/workspace_repository.dart';
import 'package:quinco/src/rust/domain/workspace.dart';
import 'package:quinco/src/services/app_logger.dart';

class AppController extends ChangeNotifier {
  AppController({WorkspaceRepository? workspaceRepository})
    : _workspacesRepository =
          workspaceRepository ?? Repositories.frb.workspace;

  final WorkspaceRepository _workspacesRepository;

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  List<Workspace> _workspaces = const [];

  int? _currentWorkspaceId;
  bool _loading = false;
  String? _error;

  List<Workspace> get workspaces => List.unmodifiable(_workspaces);

  int? get currentWorkspaceId => _currentWorkspaceId;

  bool get loading => _loading;

  String? get error => _error;

  Workspace? get current {
    for (final workspace in _workspaces) {
      if (workspace.isCurrent) return workspace;
    }
    return null;
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _workspaces = await _workspacesRepository.list();
      _currentWorkspaceId = current?.id;
    } catch (e, st) {
      log.error('加载工作空间', tag: 'AppController', error: e, stackTrace: st);
      _error = e is AppException ? e.userMessage : _l10n.loadWorkspacesFailed;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> switchTo(int id) async {
    try {
      await _workspacesRepository.switchTo(id);
    } catch (e, st) {
      log.error('切换工作空间', tag: 'AppController', error: e, stackTrace: st);
      _error = e is AppException ? e.userMessage : _l10n.switchWorkspaceFailed;
      notifyListeners();
      rethrow;
    }
    await load();
  }

  Future<Workspace> createWorkspace(
    String name, {
    String? emoji,
    String? color,
  }) async {
    final workspace = await _runWrite(
      () async {
        final created = await _workspacesRepository.create(name);
        if (emoji != null && emoji.isNotEmpty) {
          await _workspacesRepository.setEmoji(id: created.id, emoji: emoji);
        }
        if (color != null && color.isNotEmpty) {
          await _workspacesRepository.setColor(id: created.id, color: color);
        }
        return created;
      },
      action: _l10n.actionCreateWorkspace,
    );
    await load();
    return workspace;
  }

  Future<void> renameCurrent(String name) async {
    final id = _currentWorkspaceId;
    if (id == null) return;
    await _runWrite(
      () => _workspacesRepository.rename(id: id, name: name),
      action: _l10n.actionRenameWorkspace,
    );
    await load();
  }

  Future<void> updateCurrentColor(String? color) async {
    final id = _currentWorkspaceId;
    if (id == null) return;
    await _runWrite(
      () => _workspacesRepository.setColor(id: id, color: color),
      action: _l10n.actionChangeColor,
    );
    await load();
  }

  Future<void> updateCurrentEmoji(String? emoji) async {
    final id = _currentWorkspaceId;
    if (id == null) return;
    await _runWrite(
      () => _workspacesRepository.setEmoji(id: id, emoji: emoji),
      action: _l10n.actionChangeIcon,
    );
    await load();
  }

  Future<void> resetWorkspace(int id) async {
    await _runWrite(() => _workspacesRepository.reset(id), action: _l10n.actionResetWorkspace);
    await load();
  }

  Future<bool> deleteWorkspace(int id) async {
    if (id == _currentWorkspaceId) {
      log.warn('拒绝删除当前工作空间 $id', tag: 'AppController');
      _error = _l10n.cannotDeleteCurrentWorkspace();
      notifyListeners();
      return false;
    }
    await _runWrite(() => _workspacesRepository.delete(id), action: _l10n.actionDeleteWorkspace);
    await load();
    return true;
  }

  Future<T> _runWrite<T>(
    Future<T> Function() task, {
    required String action,
  }) async {
    try {
      return await task();
    } catch (e, st) {
      log.error(action, tag: 'AppController', error: e, stackTrace: st);
      _error = e is AppException ? e.userMessage : _l10n.actionFailed(action);
      notifyListeners();
      rethrow;
    }
  }
}
