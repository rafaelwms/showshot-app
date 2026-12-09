import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../services/native_bridge.dart';
import 'cursor_art.dart';

/// Gives the app's pointers the same look on every OS.
///
/// The shapes in [CursorShape] are drawn by the app itself ([cursor_art.dart])
/// and handed to the native side, which turns the image into a real cursor.
/// For anything it can't do (a platform without that native support yet, or a
/// native failure) the cursor falls back to named theme cursors — Linux only,
/// because legacy X11 themes lack the CSS names Flutter asks for and GTK then
/// shows the plain arrow — and finally to Flutter's own system cursor.
///
/// Everywhere else, and for cursors without an entry, [adaptCursor] returns
/// its argument untouched.
MouseCursor adaptCursor(MouseCursor cursor) {
  if (!_customCursorsEnabled || cursor is! SystemMouseCursor) return cursor;
  return _byKind[cursor] ?? cursor;
}

/// Platforms whose runner implements `registerCursor` + `setCursor`.
bool get _customCursorsEnabled => defaultTargetPlatform == TargetPlatform.linux;

/// Our drawing for each system cursor the app uses.
@visibleForTesting
final Map<SystemMouseCursor, CursorShape> cursorShapes = {
  SystemMouseCursors.resizeLeftRight: CursorShape.horizontal,
  SystemMouseCursors.resizeUpDown: CursorShape.vertical,
  SystemMouseCursors.resizeUpLeftDownRight: CursorShape.diagonalDown,
  SystemMouseCursors.resizeUpRightDownLeft: CursorShape.diagonalUp,
  SystemMouseCursors.move: CursorShape.move,
  SystemMouseCursors.precise: CursorShape.crosshair,
};

/// Linux theme cursor names for what we don't draw (hand, text) and as the
/// fallback for what we do, best first.
@visibleForTesting
final Map<SystemMouseCursor, List<String>> linuxCursorNames = {
  SystemMouseCursors.resizeLeftRight: [
    'ew-resize',
    'sb_h_double_arrow',
    'h_double_arrow',
    'col-resize',
  ],
  SystemMouseCursors.resizeUpDown: [
    'ns-resize',
    'sb_v_double_arrow',
    'v_double_arrow',
    'row-resize',
  ],
  SystemMouseCursors.resizeUpLeftDownRight: [
    'nwse-resize',
    'bd_double_arrow',
    'bottom_right_corner',
    'se-resize',
  ],
  SystemMouseCursors.resizeUpRightDownLeft: [
    'nesw-resize',
    'fd_double_arrow',
    'bottom_left_corner',
    'sw-resize',
  ],
  SystemMouseCursors.move: ['move', 'all-scroll', 'fleur'],
  SystemMouseCursors.precise: ['crosshair', 'cross'],
  SystemMouseCursors.grab: ['grab', 'openhand', 'hand1', 'hand2'],
  SystemMouseCursors.grabbing: ['grabbing', 'closedhand', 'fleur'],
  SystemMouseCursors.text: ['text', 'xterm'],
};

final Map<SystemMouseCursor, MouseCursor> _byKind = {
  for (final e in linuxCursorNames.entries)
    e.key: _AppCursor(e.key, cursorShapes[e.key], e.value),
};

/// Shapes already handed to the native side, as "shape@scale".
final Set<String> _registered = {};

String _cursorId(CursorShape shape, int scale) => '${shape.name}@$scale';

int _currentScale() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  final ratio = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
  return ratio.ceil().clamp(1, 4);
}

/// Draws [shape] and registers it natively once per scale. Returns its id,
/// or null when the native side refused it.
Future<String?> _ensureRegistered(CursorShape shape) async {
  final scale = _currentScale();
  final id = _cursorId(shape, scale);
  if (_registered.contains(id)) return id;
  final bitmap = await renderCursor(shape, scale);
  final ok = await NativeBridge.instance.registerCursor(
    id: id,
    rgba: bitmap.rgba,
    width: bitmap.width,
    height: bitmap.height,
    scale: scale,
    hotX: cursorHotspot,
    hotY: cursorHotspot,
  );
  if (!ok) return null;
  _registered.add(id);
  return id;
}

class _AppCursor extends MouseCursor {
  const _AppCursor(this.fallback, this.shape, this.names);

  final SystemMouseCursor fallback;
  final CursorShape? shape;
  final List<String> names;

  @override
  MouseCursorSession createSession(int device) =>
      _AppCursorSession(this, device);

  @override
  String get debugDescription => 'AppCursor(${shape?.name ?? names.first})';
}

class _AppCursorSession extends MouseCursorSession {
  _AppCursorSession(_AppCursor super.cursor, super.device);

  @override
  _AppCursor get cursor => super.cursor as _AppCursor;

  @override
  Future<void> activate() async {
    final shape = cursor.shape;
    if (shape != null) {
      final id = await _ensureRegistered(shape);
      if (id != null && await NativeBridge.instance.setCursorById(id)) return;
    }
    if (await NativeBridge.instance.setCursorByName(cursor.names)) return;
    // Same call Flutter's own system cursors make.
    await SystemChannels.mouseCursor.invokeMethod<void>(
      'activateSystemCursor',
      <String, Object?>{'device': device, 'kind': cursor.fallback.kind},
    );
  }

  @override
  void dispose() {}
}
