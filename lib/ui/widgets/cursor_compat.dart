import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../services/native_bridge.dart';

/// Linux: Flutter asks GTK for cursors by their modern CSS names
/// (`ew-resize`, `move`, `text`...). Legacy X11 themes such as `whiteglass`
/// don't have them, GTK returns no cursor, and the user sees the plain arrow.
/// Those themes do ship the same shapes under their old X11 names
/// (`sb_h_double_arrow`, `fleur`, `xterm`...), so for the cursors the app
/// depends on we try each name in turn natively and keep the system cursor
/// as the last fallback.
///
/// Everywhere else (and for cursors without an entry) [adaptCursor] returns
/// its argument untouched.
MouseCursor adaptCursor(MouseCursor cursor) {
  if (defaultTargetPlatform != TargetPlatform.linux) return cursor;
  return cursor is SystemMouseCursor ? _byKind[cursor] ?? cursor : cursor;
}

/// Candidate GDK cursor names per system cursor, best first.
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
  SystemMouseCursors.grab: ['grab', 'openhand', 'hand1', 'hand2'],
  SystemMouseCursors.grabbing: ['grabbing', 'closedhand', 'fleur'],
  SystemMouseCursors.text: ['text', 'xterm'],
};

final Map<SystemMouseCursor, MouseCursor> _byKind = {
  for (final e in linuxCursorNames.entries)
    e.key: _NativeNamedCursor(e.key, e.value),
};

/// A cursor activated through the native bridge by trying [names] in order.
class _NativeNamedCursor extends MouseCursor {
  const _NativeNamedCursor(this.fallback, this.names);

  final SystemMouseCursor fallback;
  final List<String> names;

  @override
  MouseCursorSession createSession(int device) =>
      _NativeNamedCursorSession(this, device);

  @override
  String get debugDescription => 'NativeNamedCursor(${names.first})';
}

class _NativeNamedCursorSession extends MouseCursorSession {
  _NativeNamedCursorSession(_NativeNamedCursor super.cursor, super.device);

  @override
  _NativeNamedCursor get cursor => super.cursor as _NativeNamedCursor;

  @override
  Future<void> activate() async {
    final ok = await NativeBridge.instance.setCursorByName(cursor.names);
    if (!ok) {
      // Same call Flutter's own system cursors make.
      await SystemChannels.mouseCursor.invokeMethod<void>(
        'activateSystemCursor',
        <String, Object?>{'device': device, 'kind': cursor.fallback.kind},
      );
    }
  }

  @override
  void dispose() {}
}
