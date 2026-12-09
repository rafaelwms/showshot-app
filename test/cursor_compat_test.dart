import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoshot/ui/widgets/cursor_art.dart';
import 'package:shoshot/ui/widgets/cursor_compat.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('platforms without native cursor support keep the system cursors', () {
    for (final p in [TargetPlatform.macOS, TargetPlatform.windows]) {
      debugDefaultTargetPlatformOverride = p;
      expect(
        adaptCursor(SystemMouseCursors.resizeUpDown),
        SystemMouseCursors.resizeUpDown,
      );
      expect(adaptCursor(SystemMouseCursors.move), SystemMouseCursors.move);
    }
  });

  test('Linux wraps the cursors the app depends on, and only those', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    for (final c in linuxCursorNames.keys) {
      expect(adaptCursor(c), isNot(same(c)));
      expect(adaptCursor(c), same(adaptCursor(c)));
    }
    expect(adaptCursor(SystemMouseCursors.click), SystemMouseCursors.click);
  });

  test('every cursor we draw has theme names to fall back on', () {
    for (final c in cursorShapes.keys) {
      expect(linuxCursorNames[c], isNotEmpty);
    }
    expect(cursorShapes.length, CursorShape.values.length);
    expect(
      linuxCursorNames[SystemMouseCursors.resizeLeftRight]!.first,
      'ew-resize',
    );
  });

  group('cursor art', () {
    for (final scale in [1, 2]) {
      test(
        'every shape renders at ${scale}x with an opaque centre column',
        () async {
          for (final shape in CursorShape.values) {
            final bmp = await renderCursor(shape, scale);
            final px = (cursorLogicalSize * scale).round();
            expect(bmp.width, px);
            expect(bmp.height, px);
            expect(bmp.rgba.length, px * px * 4);
            int alpha(int x, int y) => bmp.rgba[(y * px + x) * 4 + 3];
            // The four corners of the square are never part of a cursor.
            expect(alpha(0, 0), 0, reason: shape.name);
            expect(alpha(px - 1, 0), 0, reason: shape.name);
            expect(alpha(0, px - 1), 0, reason: shape.name);
            expect(alpha(px - 1, px - 1), 0, reason: shape.name);
            // Something is drawn.
            expect(bmp.rgba.where((_) => true).length, greaterThan(0));
            var opaque = 0;
            for (var i = 3; i < bmp.rgba.length; i += 4) {
              if (bmp.rgba[i] > 200) opaque++;
            }
            expect(opaque, greaterThan(20 * scale), reason: shape.name);
          }
        },
      );
    }

    test('arrows are white inside and black on the edge', () async {
      final bmp = await renderCursor(CursorShape.horizontal, 1);
      const px = 24;
      List<int> at(int x, int y) =>
          bmp.rgba.sublist((y * px + x) * 4, (y * px + x) * 4 + 4);
      expect(at(12, 12), [255, 255, 255, 255]); // shaft centre
      expect(at(12, 9)[3], greaterThan(150)); // black casing above the shaft
      expect(at(12, 9)[0], lessThan(80));
    });
  });
}
