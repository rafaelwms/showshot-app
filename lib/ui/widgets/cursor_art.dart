import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart'
    show IconData, TextDirection, TextPainter, TextSpan, TextStyle;

/// The pointer shapes the app draws itself, so they look the same on every
/// OS and in every cursor theme: white with a black outline, which stays
/// visible over both light and dark screenshots.
enum CursorShape {
  horizontal,
  vertical,
  diagonalDown, // ↖↘
  diagonalUp, // ↗↙
  move,
  crosshair,
}

/// Logical size of every cursor image; the hotspot is its centre.
const double cursorLogicalSize = 24;
const double cursorHotspot = cursorLogicalSize / 2;

/// A rendered cursor: straight (non-premultiplied) RGBA, [width] x [height]
/// pixels, drawn at [scale] device pixels per logical pixel.
class CursorBitmap {
  const CursorBitmap({
    required this.rgba,
    required this.width,
    required this.height,
    required this.scale,
  });

  final Uint8List rgba;
  final int width;
  final int height;
  final int scale;
}

/// Renders [shape] at [scale] (1 = standard, 2 = HiDPI...).
Future<CursorBitmap> renderCursor(CursorShape shape, int scale) =>
    renderCursorWith(
      (canvas) => paintCursorShape(canvas, shape),
      cursorLogicalSize,
      scale,
    );

/// Renders whatever [paint] draws in a [logicalSize] square at [scale].
Future<CursorBitmap> renderCursorWith(
  void Function(ui.Canvas canvas) paint,
  double logicalSize,
  int scale,
) async {
  final px = (logicalSize * scale).round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.scale(scale.toDouble());
  paint(canvas);
  final image = await recorder.endRecording().toImage(px, px);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return CursorBitmap(
    rgba: data!.buffer.asUint8List(),
    width: px,
    height: px,
    scale: scale,
  );
}

const double _half = 10; // arrow half length, logical px
const double _headLength = 5;
const double _headHalfWidth = 5.5;
const double _shaftHalfWidth = 1.6;
const double _outline = 2.2; // stroke width; half of it shows outside

final ui.Paint _outlinePaint = ui.Paint()
  ..style = ui.PaintingStyle.stroke
  ..strokeWidth = _outline
  ..strokeJoin = ui.StrokeJoin.round
  ..strokeCap = ui.StrokeCap.round
  ..color = const ui.Color(0xFF000000)
  ..isAntiAlias = true;

final ui.Paint _fillPaint = ui.Paint()
  ..style = ui.PaintingStyle.fill
  ..color = const ui.Color(0xFFFFFFFF)
  ..isAntiAlias = true;

/// Draws [shape] in a [cursorLogicalSize] square (origin top-left).
void paintCursorShape(ui.Canvas canvas, CursorShape shape) {
  canvas.translate(cursorHotspot, cursorHotspot);
  switch (shape) {
    case CursorShape.horizontal:
      _paintArrows(canvas, const [0]);
    case CursorShape.vertical:
      _paintArrows(canvas, const [math.pi / 2]);
    case CursorShape.diagonalDown:
      _paintArrows(canvas, const [math.pi / 4]);
    case CursorShape.diagonalUp:
      _paintArrows(canvas, const [-math.pi / 4]);
    case CursorShape.move:
      // Smaller heads: with the full-size ones the four tips touch.
      _paintArrows(
        canvas,
        const [0, math.pi / 2],
        half: 10.5,
        headLength: 4,
        headHalfWidth: 3.6,
        shaftHalfWidth: 1.3,
      );
    case CursorShape.crosshair:
      _paintCrosshair(canvas);
  }
}

/// Double-headed arrows through the centre, one per angle. All outlines go
/// first so crossing arrows merge into one white shape.
void _paintArrows(
  ui.Canvas canvas,
  List<double> angles, {
  double half = _half,
  double headLength = _headLength,
  double headHalfWidth = _headHalfWidth,
  double shaftHalfWidth = _shaftHalfWidth,
}) {
  final path = ui.Path();
  for (final angle in angles) {
    final m = Float64List(16)
      ..[0] = math.cos(angle)
      ..[1] = math.sin(angle)
      ..[4] = -math.sin(angle)
      ..[5] = math.cos(angle)
      ..[10] = 1
      ..[15] = 1;
    path.addPath(
      _doubleArrow(half, headLength, headHalfWidth, shaftHalfWidth),
      ui.Offset.zero,
      matrix4: m,
    );
  }
  canvas.drawPath(path, _outlinePaint);
  canvas.drawPath(path, _fillPaint);
}

ui.Path _doubleArrow(
  double half,
  double headLength,
  double headHalfWidth,
  double shaftHalfWidth,
) {
  final neck = half - headLength;
  return ui.Path()
    ..moveTo(-half, 0)
    ..lineTo(-neck, -headHalfWidth)
    ..lineTo(-neck, -shaftHalfWidth)
    ..lineTo(neck, -shaftHalfWidth)
    ..lineTo(neck, -headHalfWidth)
    ..lineTo(half, 0)
    ..lineTo(neck, headHalfWidth)
    ..lineTo(neck, shaftHalfWidth)
    ..lineTo(-neck, shaftHalfWidth)
    ..lineTo(-neck, headHalfWidth)
    ..close();
}

void _paintCrosshair(ui.Canvas canvas) =>
    _paintCross(canvas, gap: 2.5, reach: _half, line: 2.0);

/// A cross centred on the origin: a white [line]-wide cross from [gap] to
/// [reach], cased in the same 1.1 px black outline as the arrows.
void _paintCross(
  ui.Canvas canvas, {
  required double gap,
  required double reach,
  required double line,
}) {
  ui.Path arms(double from, double to) {
    final path = ui.Path();
    for (final s in const [-1.0, 1.0]) {
      path
        ..moveTo(s * from, 0)
        ..lineTo(s * to, 0)
        ..moveTo(0, s * from)
        ..lineTo(0, s * to);
    }
    return path;
  }

  // White line 2 px wide (thinner than the arrows' 3.2 px shaft); the black
  // casing is the same 1.1 px outline as the arrows, also past each end.
  canvas.drawPath(
    arms(gap - 1.1, reach + 1.1),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = line + 2 * 1.1
      ..strokeCap = ui.StrokeCap.butt
      ..color = const ui.Color(0xFF000000)
      ..isAntiAlias = true,
  );
  canvas.drawPath(
    arms(gap, reach),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = line
      ..strokeCap = ui.StrokeCap.butt
      ..color = const ui.Color(0xFFFFFFFF)
      ..isAntiAlias = true,
  );
}

/// Logical size of a tool cursor and where its hotspot (the cross, i.e. the
/// exact point the tool acts on) sits.
const double toolCursorSize = 36;
const double toolCursorHotspot = 11;

/// A tool's own icon next to a small cross: the cross marks where a stroke
/// starts, the icon says which tool is active. The icon sits to the lower
/// right of the hotspot, in the same white-with-black-outline as the rest.
void paintToolCursor(ui.Canvas canvas, IconData icon) {
  canvas.save();
  canvas.translate(toolCursorHotspot, toolCursorHotspot);
  _paintCross(canvas, gap: 2, reach: 7.5, line: 1.6);
  canvas.restore();

  const size = 18.0;
  const origin = ui.Offset(toolCursorHotspot + 4, toolCursorHotspot + 4);
  final glyph = String.fromCharCode(icon.codePoint);
  void draw(ui.Paint paint) {
    final painter = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          height: 1,
          foreground: paint,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, origin);
    painter.dispose();
  }

  draw(_outlinePaint);
  draw(_fillPaint);
}
