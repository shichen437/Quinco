import 'package:quinco/src/backend/quinco_backend.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/settings_repository.dart';
import 'package:quinco/src/repositories/tag_repository.dart';
import 'package:quinco/src/repositories/workspace_repository.dart';

class Repositories {
  Repositories._({
    required this.document,
    required this.tag,
    required this.workspace,
    required this.settings,
  });

  final DocumentRepository document;
  final TagRepository tag;
  final WorkspaceRepository workspace;
  final SettingsRepository settings;

  static final Repositories frb = Repositories._(
    document: DocumentRepository(const FrbQuincoBackend()),
    tag: TagRepository(const FrbQuincoBackend()),
    workspace: WorkspaceRepository(const FrbQuincoBackend()),
    settings: SettingsRepository(const FrbQuincoBackend()),
  );
}
