import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoshot/core/app_icons.dart';
import 'package:shoshot/models/annotation.dart';
import 'package:shoshot/ui/widgets/cursor_art.dart';
import 'package:shoshot/ui/widgets/cursor_compat.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('platforms without native cursor support keep the system cursors', () {
    for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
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

  test('Windows and macOS draw the same pointers as Linux', () {
    for (final p in [TargetPlatform.windows, TargetPlatform.macOS]) {
      debugDefaultTargetPlatformOverride = p;
      for (final c in cursorShapes.keys) {
        expect(adaptCursor(c), isNot(same(c)), reason: '$p $c');
      }
      // Every other system cursor is wrapped too, so it clears an app-drawn
      // pointer that would otherwise stay in force.
      final click = adaptCursor(SystemMouseCursors.click);
      expect(click, isNot(same(SystemMouseCursors.click)));
      expect(adaptCursor(SystemMouseCursors.click), same(click));
      expect(
        toolCursor(ToolType.pen, const AppIcons(false)),
        isNot(SystemMouseCursors.precise),
      );
    }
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

  group('tool cursors', () {
    const regular = AppIcons(false);
    const bold = AppIcons(true);
    final drawing = [
      ToolType.arrow,
      ToolType.line,
      ToolType.rect,
      ToolType.ellipse,
      ToolType.pen,
      ToolType.marker,
      ToolType.number,
      ToolType.blur,
      ToolType.ocr,
      ToolType.crop,
    ];

    test('Linux: each drawing tool gets its own cursor, cached', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final seen = <MouseCursor>{};
      for (final tool in drawing) {
        final cursor = toolCursor(tool, regular);
        expect(cursor, isNot(SystemMouseCursors.precise), reason: tool.name);
        expect(toolCursor(tool, regular), same(cursor), reason: tool.name);
        seen.add(cursor);
      }
      expect(seen.length, drawing.length);
      // Bold icons are a different picture.
      expect(
        toolCursor(ToolType.arrow, bold),
        isNot(same(toolCursor(ToolType.arrow, regular))),
      );
    });

    test('tools without their own pointer keep the plain crosshair', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      for (final tool in [
        ToolType.select,
        ToolType.hand,
        ToolType.text,
        ToolType.stamp,
      ]) {
        expect(
          toolCursor(tool, regular),
          same(adaptCursor(SystemMouseCursors.precise)),
          reason: tool.name,
        );
      }
    });

    test(
      'platforms without native support: plain crosshair for every tool',
      () {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        for (final tool in drawing) {
          expect(toolCursor(tool, regular), SystemMouseCursors.precise);
        }
      },
    );

    test(
      'the picture has the cross at the hotspot and the icon beside it',
      () async {
        final bmp = await renderCursorWith(
          (canvas) => paintToolCursor(canvas, regular.arrow),
          toolCursorSize,
          1,
        );
        final px = toolCursorSize.round();
        expect(bmp.width, px);
        int alpha(int x, int y) => bmp.rgba[(y * px + x) * 4 + 3];
        const hot = 11;
        // Cross arms around the hotspot (the centre itself is the gap).
        expect(alpha(hot, hot - 5), greaterThan(100));
        expect(alpha(hot + 5, hot), greaterThan(100));
        expect(alpha(hot, hot), lessThan(60));
        // The icon is drawn lower right of the cross; the far corner is empty.
        var iconPixels = 0;
        for (var y = hot + 4; y < px; y++) {
          for (var x = hot + 4; x < px; x++) {
            if (alpha(x, y) > 0) iconPixels++;
          }
        }
        expect(iconPixels, greaterThan(10));
        expect(alpha(0, px - 1), 0);
        expect(alpha(px - 1, 0), 0);
      },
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
