import 'dart:math' as math;

const double kTau = math.pi * 2.0;

double normalizeAngle(double radians) {
  final wrapped = radians % kTau;
  return wrapped < 0 ? wrapped + kTau : wrapped;
}

/// A spin plan is deterministic: the UI only has to animate rotation from
/// [startRotation] to [targetRotation] and the chosen slice is guaranteed to
/// sit under the top pointer.
class WheelPlan {
  const WheelPlan({
    required this.startRotation,
    required this.targetRotation,
    required this.delta,
    required this.index,
  });

  final double startRotation;
  final double targetRotation;
  final double delta;
  final int index;
}

WheelPlan planSpin({
  required double currentRotation,
  required int count,
  required int index,
  required double jitterFraction,
  required int turns,
}) {
  if (count < 2) throw ArgumentError.value(count, 'count', '至少需要两道菜');
  if (index < 0 || index >= count) {
    throw RangeError.range(index, 0, count - 1, 'index');
  }
  final sweep = kTau / count;
  final jitter = jitterFraction.clamp(-0.38, 0.38) * sweep;
  // Slice i is centred at -PI/2 + (i + 0.5) * sweep when unrotated.
  // The pointer is at -PI/2, so the target rotation modulo TAU is:
  final targetMod = normalizeAngle(-(index + 0.5) * sweep + jitter);
  final startMod = normalizeAngle(currentRotation);
  final forward = normalizeAngle(targetMod - startMod);
  final delta = math.max(1, turns) * kTau + forward;
  return WheelPlan(
    startRotation: currentRotation,
    targetRotation: currentRotation + delta,
    delta: delta,
    index: index,
  );
}

/// Which slice sits under the fixed top pointer for a given wheel rotation.
int sliceAtPointer(double rotation, int count) {
  if (count < 2) return 0;
  final sweep = kTau / count;
  final offset = normalizeAngle(-rotation);
  return (offset / sweep).floor() % count;
}

/// Pointer bump response after crossing a slice divider.
double pointerKick(double progress) {
  if (progress <= 0 || progress >= 1) return 0;
  return math.sin(progress * math.pi) * math.cos(progress * math.pi * 2) * 0.16;
}
