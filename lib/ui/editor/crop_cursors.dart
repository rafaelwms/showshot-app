import 'package:flutter/services.dart';

import '../../models/crop.dart';

/// The two-headed resize cursor that matches [handle]: ↔ for the sides, ↕ for
/// top and bottom, and the diagonal pair for the corners.
MouseCursor cursorForCropHandle(CropHandle handle) => switch (handle) {
  CropHandle.topLeft ||
  CropHandle.bottomRight => SystemMouseCursors.resizeUpLeftDownRight,
  CropHandle.topRight ||
  CropHandle.bottomLeft => SystemMouseCursors.resizeUpRightDownLeft,
  CropHandle.top || CropHandle.bottom => SystemMouseCursors.resizeUpDown,
  CropHandle.left || CropHandle.right => SystemMouseCursors.resizeLeftRight,
};
