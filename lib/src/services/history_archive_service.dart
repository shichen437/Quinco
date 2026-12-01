import 'dart:async';

import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;

import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/services/app_logger.dart';

class HistoryArchiveService with WidgetsBindingObserver {
  HistoryArchiveService({
    DocumentRepository? repository,
    Duration interval = const Duration(minutes: 10),
  })  : _repository = repository ?? Repositories.frb.document,
        _interval = interval;

  final DocumentRepository _repository;
  final Duration _interval;

  Timer? _timer;
  bool _running = false;

  void start() {
    if (_timer != null) return;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_interval, (_) => unawaited(_archive()));
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_archive());
    }
  }

  Future<void> _archive() async {
    if (_running) return;
    _running = true;
    try {
      final count = await _repository.archiveHistoryDue();
      if (count > 0) {
        log.debug('自动存档 $count 份历史版本', tag: 'HistoryArchive');
      }
    } catch (e, st) {
      log.error('自动存档', tag: 'HistoryArchive', error: e, stackTrace: st);
    } finally {
      _running = false;
    }
  }
}
