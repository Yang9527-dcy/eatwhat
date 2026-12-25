import 'dart:ui' as ui;

import 'package:daily/models/daily_models.dart';
import 'package:daily/widgets/wheel_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'cached wheel texture fades to transparent inside its square bounds',
    (tester) async {
      const extent = 480;
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        WheelPainter(
          dishes: kDefaultDishes,
          night: false,
          specular: Colors.white,
          warmRim: const Color(0xFFFFC7A8),
          ink: const Color(0xFF231C19),
        ).paint(canvas, const Size.square(1.0 * extent));
        final picture = recorder.endRecording();
        final image = await picture.toImage(extent, extent);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        expect(bytes, isNotNull);
        final rgba = bytes!.buffer.asUint8List();
        int alpha(int x, int y) => rgba[(y * extent + x) * 4 + 3];

        // Regression guard for the rectangular shadow that canvas.drawShadow
        // used to leave when the wheel was rasterised into a square texture.
        // Every pixel on the four borders must be fully transparent.
        var maxBorderAlpha = 0;
        for (var i = 0; i < extent; i++) {
          for (final a in [
            alpha(i, 0),
            alpha(i, extent - 1),
            alpha(0, i),
            alpha(extent - 1, i),
          ]) {
            if (a > maxBorderAlpha) maxBorderAlpha = a;
          }
        }
        // Gradient quantisation can leave at most a couple of alpha levels.
        expect(maxBorderAlpha, lessThanOrEqualTo(3));
        // The coloured wheel itself is still opaque between the spokes.
        expect(alpha(extent * 3 ~/ 4, extent ~/ 2), greaterThan(240));
        expect(alpha(extent * 3 ~/ 4, extent ~/ 2 - 30), greaterThan(200));

        image.dispose();
        picture.dispose();
      });
    },
  );
}
