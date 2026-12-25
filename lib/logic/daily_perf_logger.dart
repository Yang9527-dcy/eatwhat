import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Opt-in frame telemetry for real-device verification:
/// `flutter build apk --profile --dart-define=DAILY_PERF=true`.
///
/// FPS comes from engine vsync timestamps in a rolling ~1.2 s window. UI and
/// raster times are the engine's reported frame phases, not a timer estimate.
/// The default shipping build never starts this logger or prints telemetry.
class DailyPerfLogger {
  DailyPerfLogger._();

  static const bool enabled = bool.fromEnvironment('DAILY_PERF');
  static final DailyPerfLogger instance = DailyPerfLogger._();

  static const int _warmupMicros = 1600 * 1000;
  static const int _retentionMicros = 1200 * 1000;
  static const int _capacity = 512;

  final Int64List _vsyncUs = Int64List(_capacity);
  final Int64List _finishUs = Int64List(_capacity);
  final Int32List _uiUs = Int32List(_capacity);
  final Int32List _rasterUs = Int32List(_capacity);
  final List<int> _scratch = List<int>.filled(_capacity, 0);
  int _head = 0;
  int _length = 0;
  int _warmupEndsAt = 0;
  int _lastLogAt = 0;
  bool _started = false;

  static void startIfEnabled() {
    if (enabled) instance._start();
  }

  void _start() {
    if (_started) return;
    _started = true;
    _warmupEndsAt = DateTime.now().microsecondsSinceEpoch + _warmupMicros;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    Timer.periodic(const Duration(milliseconds: 520), (_) => _log());
  }

  void _onTimings(List<FrameTiming> timings) {
    final now = DateTime.now().microsecondsSinceEpoch;
    if (now < _warmupEndsAt) return;
    for (final timing in timings) {
      final vsync = timing.timestampInMicroseconds(ui.FramePhase.vsyncStart);
      final finish = timing.timestampInMicroseconds(ui.FramePhase.rasterFinish);
      if (vsync <= 0 || finish <= 0) continue;
      final slot = _head;
      _vsyncUs[slot] = vsync;
      _finishUs[slot] = finish;
      _uiUs[slot] = timing.buildDuration.inMicroseconds;
      _rasterUs[slot] = timing.rasterDuration.inMicroseconds;
      _head = (slot + 1) % _capacity;
      if (_length < _capacity) _length++;
    }
  }

  void _log() {
    final now = DateTime.now().microsecondsSinceEpoch;
    if (now < _warmupEndsAt || _length < 2) return;
    final newest = (_head - 1 + _capacity) % _capacity;
    final cutoff = _finishUs[newest] - _retentionMicros;
    var count = 0;
    var minVsync = 0;
    var maxVsync = 0;
    var uiSum = 0;
    var rasterSum = 0;
    var worstRaster = 0;
    for (var k = 0; k < _length; k++) {
      final idx = (_head - 1 - k + _capacity * 2) % _capacity;
      if (_finishUs[idx] < cutoff) break;
      final vsync = _vsyncUs[idx];
      if (count == 0) {
        minVsync = vsync;
        maxVsync = vsync;
      } else {
        if (vsync < minVsync) minVsync = vsync;
        if (vsync > maxVsync) maxVsync = vsync;
      }
      final ui = _uiUs[idx];
      final raster = _rasterUs[idx];
      uiSum += ui;
      rasterSum += raster;
      if (raster > worstRaster) worstRaster = raster;
      _scratch[count] = raster;
      count++;
    }
    if (count < 4 || maxVsync <= minVsync) return;
    final sorted = _scratch.sublist(0, count)..sort();
    final p95 = sorted[((count - 1) * 0.95).round().clamp(0, count - 1)];
    final fps = (count - 1) * 1000000.0 / (maxVsync - minVsync);
    final avgUi = uiSum / count / 1000.0;
    final avgRaster = rasterSum / count / 1000.0;
    if (now - _lastLogAt >= 480 * 1000) {
      _lastLogAt = now;
      debugPrint(
        'DAILY_PERF fps=${fps.toStringAsFixed(1)} frames=$count '
        'vsync_ms=${((maxVsync - minVsync) / (count - 1) / 1000.0).toStringAsFixed(2)} '
        'avg_ui_ms=${avgUi.toStringAsFixed(2)} '
        'avg_raster_ms=${avgRaster.toStringAsFixed(2)} '
        'p95_raster_ms=${(p95 / 1000.0).toStringAsFixed(2)} '
        'worst_raster_ms=${(worstRaster / 1000.0).toStringAsFixed(2)}',
      );
    }
  }
}
