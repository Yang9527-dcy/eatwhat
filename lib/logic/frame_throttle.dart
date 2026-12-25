import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// A lightweight notifier that samples an animation at most once per
/// [minInterval]. The 6 ms default follows every vsync on 60–120 Hz panels,
/// so decorative atmosphere and the interactive layers share the same smooth
/// rhythm. A larger interval can still be passed explicitly by battery-saving
/// callers.
class FrameThrottle extends ChangeNotifier implements ValueListenable<double> {
  FrameThrottle(
    this.source, {
    this.minInterval = const Duration(milliseconds: 6),
  }) {
    source.addListener(_onTick);
  }

  final ValueListenable<double> source;
  final Duration minInterval;
  Duration _lastNotify = Duration.zero;
  bool _disposed = false;

  @override
  double get value => source.value;

  void _onTick() {
    if (_disposed) return;
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (now < _lastNotify) _lastNotify = Duration.zero;
    if (_lastNotify == Duration.zero || now - _lastNotify >= minInterval) {
      _lastNotify = now;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    source.removeListener(_onTick);
    super.dispose();
  }
}
