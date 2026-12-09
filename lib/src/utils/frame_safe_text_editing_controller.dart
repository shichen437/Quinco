import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class FrameSafeTextEditingController extends TextEditingController {
  FrameSafeTextEditingController({super.text});

  // ignore: use_super_parameters
  FrameSafeTextEditingController.fromValue(TextEditingValue? value)
      : super.fromValue(value);

  bool _deferring = false;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (_disposed) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_deferring) return;
      _deferring = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _deferring = false;
        if (!_disposed) super.notifyListeners();
      });
      return;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
