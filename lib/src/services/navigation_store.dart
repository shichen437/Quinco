import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'app_logger.dart';
import 'app_paths.dart';

const String _kNavigationFileName = 'quinco_navigation.json';

@immutable
class NavSnapshot {
  const NavSnapshot({
    required this.workspaceId,
    required this.destination,
    this.documentId,
    this.tagId,
  });

  final int workspaceId;

  final String destination;

  final String? documentId;

  final int? tagId;

  static NavSnapshot? tryParse(Map<String, Object?> json) {
    final workspaceId = json['workspaceId'];
    final destination = json['destination'];
    if (workspaceId is! int || destination is! String) return null;
    final documentId = json['documentId'];
    final tagId = json['tagId'];
    return NavSnapshot(
      workspaceId: workspaceId,
      destination: destination,
      documentId: documentId is String ? documentId : null,
      tagId: tagId is int ? tagId : null,
    );
  }

  Map<String, Object?> toJson() => {
    'workspaceId': workspaceId,
    'destination': destination,
    if (documentId != null) 'documentId': documentId,
    if (tagId != null) 'tagId': tagId,
  };

  @override
  int get hashCode =>
      workspaceId.hashCode ^
      destination.hashCode ^
      documentId.hashCode ^
      tagId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NavSnapshot &&
          runtimeType == other.runtimeType &&
          workspaceId == other.workspaceId &&
          destination == other.destination &&
          documentId == other.documentId &&
          tagId == other.tagId;
}

class NavigationStore {
  const NavigationStore({this._directoryResolver});

  final String? Function()? _directoryResolver;

  Future<NavSnapshot?> load() async {
    try {
      final file = File(p.join(await _resolveDir(), _kNavigationFileName));
      if (!await file.exists()) return null;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      return NavSnapshot.tryParse(decoded.cast<String, Object?>());
    } catch (e) {
      log.warn('读取导航状态失败', error: e);
      return null;
    }
  }

  Future<void> save(NavSnapshot snapshot) async {
    try {
      final file = File(p.join(await _resolveDir(), _kNavigationFileName));
      await file.writeAsString(jsonEncode(snapshot.toJson()));
    } catch (e) {
      log.warn('保存导航状态失败', error: e);
    }
  }

  Future<String> _resolveDir() async =>
      _directoryResolver?.call() ?? await resolveAppDataDir();
}
