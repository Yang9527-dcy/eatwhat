import 'dart:math' as math;

import 'package:daily/logic/wheel_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('wheel geometry', () {
    test('every planned spin lands the chosen slice under the pointer', () {
      for (final count in [
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        16,
        24,
        32,
        64,
        96,
        128,
      ]) {
        for (var index = 0; index < count; index++) {
          for (final jitter in [-0.28, -0.11, 0.0, 0.17, 0.28]) {
            for (final current in [0.0, 0.73, 5.1, 19.4, 44.0]) {
              final plan = planSpin(
                currentRotation: current,
                count: count,
                index: index,
                jitterFraction: jitter,
                turns: 6,
              );
              expect(plan.delta, greaterThan(6 * kTau));
              expect(plan.targetRotation, closeTo(current + plan.delta, 1e-9));
              expect(
                sliceAtPointer(plan.targetRotation, count),
                index,
                reason:
                    'count=$count index=$index jitter=$jitter current=$current',
              );
              expect(sliceAtPointer(plan.targetRotation - kTau, count), index);
            }
          }
        }
      }
    });

    test(
      'jitter is clamped so a plan can never cross into a neighbouring slice',
      () {
        final plan = planSpin(
          currentRotation: 1.2,
          count: 7,
          index: 3,
          jitterFraction: 5.0,
          turns: 6,
        );
        expect(sliceAtPointer(plan.targetRotation, 7), 3);
      },
    );

    test('sliceAtPointer is stable at exact boundaries and full turns', () {
      for (final count in [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 32, 128]) {
        final sweep = kTau / count;
        for (var i = 0; i < count; i++) {
          // Rotate so the pointer sits just inside the middle of slice i.
          final rotation = -(i + 0.5) * sweep + 9 * kTau;
          expect(sliceAtPointer(rotation, count), i);
        }
      }
    });

    test('invalid counts and indices are rejected', () {
      expect(
        () => planSpin(
          currentRotation: 0,
          count: 1,
          index: 0,
          jitterFraction: 0,
          turns: 6,
        ),
        throwsArgumentError,
      );
      expect(
        () => planSpin(
          currentRotation: 0,
          count: 4,
          index: 4,
          jitterFraction: 0,
          turns: 6,
        ),
        throwsRangeError,
      );
      expect(
        () => planSpin(
          currentRotation: 0,
          count: 4,
          index: -1,
          jitterFraction: 0,
          turns: 6,
        ),
        throwsRangeError,
      );
      expect(sliceAtPointer(2.0, 1), 0);
    });

    test('normalizeAngle always returns a positive angle in [0, tau)', () {
      for (final angle in [-100.0, -kTau, -0.1, 0.0, 0.1, kTau, 123.4]) {
        final normalized = normalizeAngle(angle);
        expect(normalized, greaterThanOrEqualTo(0));
        expect(normalized, lessThan(kTau));
        expect(math.sin(normalized), closeTo(math.sin(angle), 1e-9));
        expect(math.cos(normalized), closeTo(math.cos(angle), 1e-9));
      }
    });

    test(
      'pointer kick is a short damped bump that starts and ends at rest',
      () {
        expect(pointerKick(-0.2), 0);
        expect(pointerKick(0), 0);
        expect(pointerKick(1), 0);
        expect(pointerKick(1.3), 0);
        expect(pointerKick(0.2).abs(), greaterThan(0.01));
        expect(pointerKick(0.2), lessThanOrEqualTo(0.16));
      },
    );
  });
}
