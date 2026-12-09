import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoshot/ui/widgets/cursor_compat.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('other platforms keep the system cursors untouched', () {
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
    expect(adaptCursor(SystemMouseCursors.precise), SystemMouseCursors.precise);
    expect(adaptCursor(SystemMouseCursors.click), SystemMouseCursors.click);
  });

  test(
    'every candidate list starts with the modern name and has a legacy one',
    () {
      for (final names in linuxCursorNames.values) {
        expect(names.length, greaterThanOrEqualTo(2));
      }
      expect(
        linuxCursorNames[SystemMouseCursors.resizeLeftRight]!.first,
        'ew-resize',
      );
      expect(linuxCursorNames[SystemMouseCursors.move], contains('fleur'));
    },
  );
}
