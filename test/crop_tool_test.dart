import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoshot/models/annotation.dart';
import 'package:shoshot/ui/editor/editor_controller.dart';

Future<ui.Image> _image(int w, int h) async {
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawRect(
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF336699),
  );
  return rec.endRecording().toImage(w, h);
}

void main() {
  late EditorController c;

  setUp(() async {
    final image = await _image(400, 300);
    c = EditorController(
      image: image,
      pixelRatio: 1,
      initialTool: ToolType.rect,
    );
  });

  tearDown(() => c.dispose());

  test('selecting the crop tool selects nothing yet (armed)', () {
    c.setTool(ToolType.crop);
    expect(c.tool, ToolType.crop);
    expect(c.isCropArmed, isTrue);
    expect(c.isCropping, isFalse);
    expect(c.cropRect, isNull);
  });

  test('dragging an area creates the rectangle and ends the armed state', () {
    c.setTool(ToolType.crop);
    c.pointerDown(const Offset(50, 40));
    c.pointerMove(const Offset(200, 160));
    c.pointerUp(const Offset(200, 160));
    expect(c.isCropArmed, isFalse);
    expect(c.isCropping, isTrue);
    expect(c.cropRect, const Rect.fromLTRB(50, 40, 200, 160));
  });

  test('a click or a sliver of a drag keeps the tool armed', () {
    c.setTool(ToolType.crop);
    c.pointerDown(const Offset(50, 40));
    c.pointerUp(const Offset(50, 40));
    expect(c.isCropArmed, isTrue);
    c.pointerDown(const Offset(50, 40));
    c.pointerMove(const Offset(54, 43));
    c.pointerUp(const Offset(54, 43));
    expect(c.isCropArmed, isTrue);
    expect(c.cropRect, isNull);
  });

  test('the rectangle shows up as soon as the drag is big enough', () {
    c.setTool(ToolType.crop);
    c.pointerDown(const Offset(50, 40));
    c.pointerMove(const Offset(53, 42));
    expect(c.isCropping, isFalse);
    c.pointerMove(const Offset(120, 100));
    expect(c.isCropping, isTrue);
  });

  test('Esc (cancelCrop) leaves an armed tool for the previous one', () {
    c.setTool(ToolType.crop);
    c.cancelCrop();
    expect(c.tool, ToolType.rect);
    expect(c.isCropArmed, isFalse);
  });

  test('the rectangle can be adjusted after it was drawn', () {
    c.setTool(ToolType.crop);
    c.pointerDown(const Offset(50, 40));
    c.pointerMove(const Offset(200, 160));
    c.pointerUp(const Offset(200, 160));
    // Drag inside: moves it.
    c.pointerDown(const Offset(100, 100));
    c.pointerMove(const Offset(110, 105));
    c.pointerUp(const Offset(110, 105));
    expect(c.cropRect, const Rect.fromLTRB(60, 45, 210, 165));
  });

  test('switching tool while armed leaves nothing behind', () {
    c.setTool(ToolType.crop);
    c.setTool(ToolType.arrow);
    expect(c.isCropArmed, isFalse);
    expect(c.cropRect, isNull);
  });

  test('Alt held is tracked for the stamp target', () {
    expect(c.altHeld.value, isFalse);
    c.setAltHeld(true);
    expect(c.altHeld.value, isTrue);
    c.setAltHeld(false);
    expect(c.altHeld.value, isFalse);
  });
}
