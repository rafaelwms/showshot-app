import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/app_icons.dart';
import '../../models/annotation.dart';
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
  final known = _byKind[cursor];
  if (known != null) return known;
  // Linux needs nothing else. Elsewhere an app-drawn pointer stays in force
  // until told otherwise, so every other system cursor must say so first.
  if (defaultTargetPlatform == TargetPlatform.linux) return cursor;
  return _plain[cursor] ??= _AppCursor(
    fallback: cursor,
    baseId: null,
    names: const [],
    paint: null,
    size: cursorLogicalSize,
    hot: cursorHotspot,
  );
}

final Map<SystemMouseCursor, MouseCursor> _plain = {};

/// Platforms whose runner implements `registerCursor` + `setCursor`: all the
/// desktop ones, so the pointers look the same everywhere.
bool get _customCursorsEnabled =>
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.macOS;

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
    e.key: _AppCursor(
      fallback: e.key,
      baseId: cursorShapes[e.key]?.name,
      names: e.value,
      paint: cursorShapes[e.key] == null
          ? null
          : (canvas) => paintCursorShape(canvas, cursorShapes[e.key]!),
      size: cursorLogicalSize,
      hot: cursorHotspot,
    ),
};

/// The pointer for a drawing tool: its own icon next to a small cross at the
/// exact point the tool acts on. Tools without one (select, hand, text,
/// clone stamp) and platforms without native cursor support get the plain
/// crosshair (`precise`), as before.
MouseCursor toolCursor(ToolType tool, AppIcons icons) {
  final glyph = switch (tool) {
    ToolType.arrow => icons.arrow,
    ToolType.line => icons.line,
    ToolType.rect => icons.rect,
    ToolType.ellipse => icons.ellipse,
    ToolType.pen => icons.pen,
    ToolType.marker => icons.marker,
    ToolType.number => icons.number,
    ToolType.blur => icons.blur,
    ToolType.ocr => icons.ocr,
    ToolType.qr => icons.qr,
    ToolType.crop => icons.crop,
    _ => null,
  };
  if (glyph == null || !_customCursorsEnabled) {
    return adaptCursor(SystemMouseCursors.precise);
  }
  final key = '${tool.name}:${icons.bold}';
  return _toolCursors[key] ??= _AppCursor(
    fallback: SystemMouseCursors.precise,
    baseId: 'tool-${tool.name}-${icons.bold ? 'bold' : 'regular'}',
    names: linuxCursorNames[SystemMouseCursors.precise]!,
    paint: (canvas) => paintToolCursor(canvas, glyph),
    size: toolCursorSize,
    hot: toolCursorHotspot,
  );
}

final Map<String, MouseCursor> _toolCursors = {};

/// Tool cursor keys currently cached (for tests).
@visibleForTesting
int get toolCursorCacheSize => _toolCursors.length;

/// Shapes already handed to the native side, as "shape@scale".
final Set<String> _registered = {};

String _cursorId(String baseId, int scale) => '$baseId@$scale';

int _currentScale() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  final ratio = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
  return ratio.ceil().clamp(1, 4);
}

/// Draws [cursor] and registers it natively once per scale. Returns its id,
/// or null when the native side refused it.
Future<String?> _ensureRegistered(_AppCursor cursor) async {
  final scale = _currentScale();
  final id = _cursorId(cursor.baseId!, scale);
  if (_registered.contains(id)) return id;
  final bitmap = await renderCursorWith(cursor.paint!, cursor.size, scale);
  final ok = await NativeBridge.instance.registerCursor(
    id: id,
    rgba: bitmap.rgba,
    width: bitmap.width,
    height: bitmap.height,
    scale: scale,
    hotX: cursor.hot,
    hotY: cursor.hot,
  );
  if (!ok) return null;
  _registered.add(id);
  return id;
}

class _AppCursor extends MouseCursor {
  const _AppCursor({
    required this.fallback,
    required this.baseId,
    required this.names,
    required this.paint,
    required this.size,
    required this.hot,
  });

  final SystemMouseCursor fallback;

  /// Id the image is registered under (plus the scale); null = no drawing,
  /// only theme names.
  final String? baseId;
  final List<String> names;
  final void Function(Canvas canvas)? paint;
  final double size;
  final double hot;

  @override
  MouseCursorSession createSession(int device) =>
      _AppCursorSession(this, device);

  @override
  String get debugDescription => 'AppCursor(${baseId ?? names.first})';
}

class _AppCursorSession extends MouseCursorSession {
  _AppCursorSession(_AppCursor super.cursor, super.device);

  @override
  _AppCursor get cursor => super.cursor as _AppCursor;

  @override
  Future<void> activate() async {
    if (cursor.paint != null) {
      final id = await _ensureRegistered(cursor);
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
