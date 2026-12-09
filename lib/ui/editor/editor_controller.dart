import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/annotation.dart';
import '../../models/crop.dart';
import '../../models/edit_history.dart';
import '../../services/export_service.dart';

enum _DragKind { draw, move, handle, rotate, crop }

enum _CropAction { move, resize, create }

/// One history entry: everything an undo has to put back. Images are
/// immutable `ui.Image`s, so a snapshot just keeps references.
class EditorSnapshot {
  const EditorSnapshot(this.annotations, this.image);

  final List<Annotation> annotations;
  final ui.Image image;
}

/// Editor state: annotations, tool, style, selection, undo/redo and zoom.
///
/// All geometry is in image pixel coordinates; the view maps pointer events
/// through [transformation].
class EditorController extends ChangeNotifier {
  EditorController({
    required ui.Image image,
    required this.pixelRatio,
    this.onOcrRegion,
    this.onQrRegion,
    this.onToolSettingsChanged,
    ToolType? initialTool,
    AnnotationStyle? initialStyle,
  }) : documentImage = image,
       _image = image,
       _tool = initialTool ?? ToolType.arrow,
       _style = initialStyle ?? _defaultStyle(pixelRatio),
       _rememberedStyle = initialStyle ?? _defaultStyle(pixelRatio),
       _ocrDraftStyle = AnnotationStyle(
         color: AppColors.cyan,
         strokeWidth: (2 * pixelRatio).roundToDouble(),
       );

  /// The image the editor was opened with. Owned by the capture flow
  /// (`EditorDocument`), never disposed here; `EditorScreen` compares it with
  /// the flow's document to detect a *new* document (the current [image] stops
  /// matching after a crop).
  final ui.Image documentImage;

  /// The image being edited: [documentImage] until a crop replaces it. The
  /// images a crop creates are owned by this controller (see [_owned]).
  ui.Image _image;
  ui.Image get image => _image;

  final double pixelRatio;
  final transformation = TransformationController();

  /// Called with the selected region (image pixel coordinates) when the
  /// user finishes an [ToolType.ocr] drag. The screen owns recognizing and
  /// copying the text — the controller only reports *where*.
  final void Function(Rect rect)? onOcrRegion;

  /// Same for a [ToolType.qr] drag: the screen reads the QR code(s) in it.
  final void Function(Rect rect)? onQrRegion;

  /// Called after an *explicit* user change of the active tool ([setTool]) or
  /// style ([setStyle], i.e. the properties bar). Style syncs caused by
  /// selecting/resizing an annotation assign `_style` directly and do not
  /// call this, so they never overwrite remembered defaults. Fires on every
  /// slider tick: the listener is expected to debounce.
  final VoidCallback? onToolSettingsChanged;

  /// Clone stamp: the Alt-click source and the aligned offset. Per editor
  /// session only (never remembered).
  final StampSourceState stampSource = StampSourceState();

  /// Pointer position (image pixels) while the stamp tool is active, for the
  /// brush cursor and the moving source crosshair. A separate notifier so a
  /// mouse move repaints only the small overlay, not every annotation (the
  /// stamps re-rasterize a layer each time they are painted).
  final ValueNotifier<Offset?> hover = ValueNotifier<Offset?>(null);

  /// Alt (Option) is held: with the clone stamp tool the source target
  /// follows the pointer, ready to be clicked into place. A notifier, like
  /// [hover], so a key press doesn't repaint every annotation.
  final ValueNotifier<bool> altHeld = ValueNotifier<bool>(false);

  bool _disposed = false;

  void setAltHeld(bool held) {
    if (_disposed || altHeld.value == held) return;
    altHeld.value = held;
  }

  /// Updates [hover]; ignored after [dispose] (a MouseRegion can still fire
  /// `onExit` while the editor is being torn down).
  void setHover(Offset? point) {
    if (_disposed || hover.value == point) return;
    hover.value = point;
  }

  /// Fixed look for the OCR selection rectangle, independent of the user's
  /// current annotation style — it's a selection, not a drawn shape.
  final AnnotationStyle _ocrDraftStyle;

  static const maxHistory = 100;

  List<Annotation> _annotations = [];
  final EditHistory<EditorSnapshot> _history = EditHistory(
    maxEntries: maxHistory,
  );

  /// Images this controller created (crop results) and must dispose once no
  /// history entry nor the current state refers to them. [documentImage] is
  /// never in here.
  final List<ui.Image> _owned = [];

  // Crop tool state. `_cropRect != null` means a crop is in progress.
  Rect? _cropRect;
  CropRatio _cropRatio = CropRatio.free;
  ToolType _toolBeforeCrop = ToolType.arrow;
  _CropAction _cropAction = _CropAction.create;
  CropHandle? _cropHandle;
  Rect? _cropOrigin;
  bool _applyingCrop = false;

  /// Set when the image changed (crop, undo/redo of a crop): the screen
  /// re-fits the viewport on the next layout.
  bool fitRequested = false;

  ToolType _tool;
  AnnotationStyle _style;

  /// The last style the user chose explicitly ([setStyle]), for "Remember
  /// tool settings". Unlike [_style] it is not touched when selecting or
  /// resizing an annotation syncs the properties bar to that annotation.
  AnnotationStyle _rememberedStyle;
  String? _selectedId;
  Annotation? _draft;
  int _numberCounter = 1;
  bool _spaceHeld = false;

  // Text editing.
  TextAnnotation? _editingText;
  bool _editingIsNew = false;

  // Drag state.
  _DragKind? _drag;
  Offset? _dragStart;
  Annotation? _dragOriginal;
  int _dragHandle = -1;
  Offset? _dragPivot;
  double _dragAngle0 = 0;
  List<Annotation>? _preDragSnapshot;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------

  List<Annotation> get annotations => _annotations;
  ToolType get tool => _tool;
  AnnotationStyle get style => _style;
  AnnotationStyle get rememberedStyle => _rememberedStyle;

  static AnnotationStyle _defaultStyle(double pixelRatio) => AnnotationStyle(
    color: AppColors.palette.first,
    strokeWidth: (3 * pixelRatio).roundToDouble(),
    fontSize: (20 * pixelRatio).roundToDouble(),
    brushSize: (40 * pixelRatio).roundToDouble(),
  );
  String? get selectedId => _selectedId;
  Annotation? get draft => _draft;
  TextAnnotation? get editingText => _editingText;
  bool get isEditingText => _editingText != null;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;
  bool get isCropping => _cropRect != null;

  /// The crop tool is active but no area has been dragged yet.
  bool get isCropArmed => _tool == ToolType.crop && _cropRect == null;

  /// On-screen reach (image pixels) of the crop handles: a fixed 10 screen
  /// pixels whatever the zoom.
  double get _cropTolerance => 10 / math.max(zoom, 0.01);

  /// The crop handle under [p], for cursor feedback and for starting a resize.
  CropHandle? cropHandleAt(Offset p) {
    final rect = _cropRect;
    return rect == null ? null : hitCropHandle(rect, p, _cropTolerance);
  }

  bool isInsideCrop(Offset p) => _cropRect?.contains(p) ?? false;

  /// The handle being dragged right now (resize), so the cursor keeps its
  /// arrows even when the pointer drifts off the handle.
  CropHandle? get activeCropHandle =>
      _drag == _DragKind.crop && _cropAction == _CropAction.resize
      ? _cropHandle
      : null;

  /// True while the whole crop rect is being dragged.
  bool get isMovingCrop =>
      _drag == _DragKind.crop && _cropAction == _CropAction.move;
  Rect? get cropRect => _cropRect;
  CropRatio get cropRatio => _cropRatio;
  bool get hasAnnotations => _annotations.isNotEmpty;
  bool get hasStampSource => stampSource.hasSource;
  bool get spaceHeld => _spaceHeld;
  bool get panEnabled => _tool == ToolType.hand || _spaceHeld;
  Size get imageSize => Size(image.width.toDouble(), image.height.toDouble());

  Annotation? get selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final a in _annotations) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Annotations to paint (the one being edited as text is hidden; the draft
  /// is appended on top).
  List<Annotation> get paintable => [
    for (final a in _annotations)
      if (a.id != _editingText?.id) a,
    ?_draft,
  ];

  /// Everything that should end up in the exported image.
  List<Annotation> get exportable => _annotations;

  /// Current scale factor. Reads the X axis directly: `getMaxScaleOnAxis`
  /// would report 1.0 for any zoom below 100% because the Z axis stays at 1.
  double get zoom => transformation.value.storage[0];

  // ---------------------------------------------------------------------------
  // Tool & style
  // ---------------------------------------------------------------------------

  void setTool(ToolType tool) {
    if (_tool == tool) return;
    commitTextEditing();
    // Switching away from the crop tool cancels the crop in progress.
    if (_tool == ToolType.crop) _clearCrop();
    if (tool == ToolType.crop) {
      // The tool starts armed: nothing selected until the user drags the
      // area to keep (the options bar appears with that rectangle).
      _toolBeforeCrop = _tool;
      _cropRect = null;
      _cropRatio = CropRatio.free;
      hover.value = null;
    }
    _tool = tool;
    if (tool != ToolType.select) _selectedId = null;
    notifyListeners();
    onToolSettingsChanged?.call();
  }

  void setStyle(AnnotationStyle style) {
    _style = style;
    _rememberedStyle = style;
    final current = selected;
    if (current != null) {
      _pushHistory();
      _replace(current.withStyle(style));
    } else if (_editingText != null) {
      _editingText = _editingText!.withStyle(style) as TextAnnotation;
    }
    notifyListeners();
    onToolSettingsChanged?.call();
  }

  /// Sets the clone stamp source (Alt-click). The next stroke fixes the
  /// offset from it.
  void setStampSource(Offset point) {
    stampSource.setSource(point);
    notifyListeners();
  }

  void setSpaceHeld(bool held) {
    if (_spaceHeld == held) return;
    _spaceHeld = held;
    notifyListeners();
  }

  void selectAnnotation(String? id) {
    _selectedId = id;
    if (id != null) {
      final current = selected;
      if (current != null) _style = current.style;
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // History
  // ---------------------------------------------------------------------------

  /// Records the state before a change: [annotations] (default: the current
  /// ones) together with the current image.
  void _pushHistory([List<Annotation>? annotations]) {
    final dropped = _history.push(
      EditorSnapshot(annotations ?? List.of(_annotations), _image),
    );
    if (dropped.isNotEmpty) _releaseUnreferenced();
  }

  /// Disposes the images this controller created that neither the current
  /// state nor any history entry refers to any more (a crop that fell off the
  /// redo stack or past [maxHistory]). Identity comparison on purpose.
  void _releaseUnreferenced() {
    final live = <ui.Image>[_image, for (final s in _history.entries) s.image];
    _owned.removeWhere((image) {
      if (live.any((other) => identical(other, image))) return false;
      image.dispose();
      return true;
    });
  }

  void _restore(EditorSnapshot snapshot) {
    final imageChanged = !identical(snapshot.image, _image);
    _annotations = snapshot.annotations;
    _image = snapshot.image;
    _selectedId = null;
    if (imageChanged) {
      fitRequested = true;
      stampSource.clear(); // its point was in the other image's space
    }
  }

  void undo() {
    commitTextEditing();
    _clearCropForHistory();
    final snapshot = _history.undo(
      EditorSnapshot(List.of(_annotations), _image),
    );
    if (snapshot == null) return;
    _restore(snapshot);
    notifyListeners();
  }

  void redo() {
    commitTextEditing();
    _clearCropForHistory();
    final snapshot = _history.redo(
      EditorSnapshot(List.of(_annotations), _image),
    );
    if (snapshot == null) return;
    _restore(snapshot);
    notifyListeners();
  }

  /// A crop in progress is abandoned (back to the previous tool) before an
  /// undo/redo/clear touches the document it was drawn on.
  void _clearCropForHistory() {
    if (_tool == ToolType.crop) cancelCrop();
  }

  void deleteSelected() {
    final id = _selectedId;
    if (id == null) return;
    _pushHistory();
    _annotations = _annotations.where((a) => a.id != id).toList();
    _selectedId = null;
    notifyListeners();
  }

  void clearAll() {
    commitTextEditing();
    _clearCropForHistory();
    if (_annotations.isEmpty) return;
    _pushHistory();
    _annotations = [];
    _selectedId = null;
    _numberCounter = 1;
    notifyListeners();
  }

  void _replace(Annotation annotation) {
    _annotations = [
      for (final a in _annotations) a.id == annotation.id ? annotation : a,
    ];
  }

  // ---------------------------------------------------------------------------
  // Pointer interaction (image coordinates)
  // ---------------------------------------------------------------------------

  double _tolerance() => 8 / math.max(zoom, 0.01);

  /// [alt] is Alt (Option on macOS) held at the click: with the stamp tool it
  /// sets the source instead of painting.
  void pointerDown(Offset p, {bool alt = false}) {
    if (panEnabled || _applyingCrop) return;
    switch (_tool) {
      case ToolType.hand:
        return;
      case ToolType.crop:
        _cropPointerDown(p);
      case ToolType.select:
        _selectAt(p);
      case ToolType.text:
        _startText(p);
      case ToolType.number:
        commitTextEditing();
        _pushHistory();
        _annotations = [
          ..._annotations,
          NumberAnnotation(
            id: newAnnotationId(),
            style: _style,
            center: p,
            number: _numberCounter++,
          ),
        ];
        notifyListeners();
      case ToolType.pen:
      case ToolType.marker:
        commitTextEditing();
        _draft = StrokeAnnotation(
          id: newAnnotationId(),
          style: _style,
          points: [p],
          marker: _tool == ToolType.marker,
        );
        _drag = _DragKind.draw;
        _dragStart = p;
        notifyListeners();
      case ToolType.arrow:
      case ToolType.line:
      case ToolType.rect:
      case ToolType.ellipse:
      case ToolType.blur:
        commitTextEditing();
        _draft = ShapeAnnotation(
          id: newAnnotationId(),
          style: _style,
          kind: switch (_tool) {
            ToolType.arrow => ShapeKind.arrow,
            ToolType.line => ShapeKind.line,
            ToolType.rect => ShapeKind.rect,
            ToolType.ellipse => ShapeKind.ellipse,
            _ => ShapeKind.blur,
          },
          start: p,
          end: p,
        );
        _drag = _DragKind.draw;
        _dragStart = p;
        notifyListeners();
      case ToolType.stamp:
        commitTextEditing();
        if (alt) {
          setStampSource(p);
          return;
        }
        // Nothing to copy from yet: the properties bar shows the hint.
        if (!stampSource.hasSource) return;
        // The first stroke after a new source fixes the offset; later
        // strokes reuse it (aligned mode).
        _draft = StampAnnotation(
          id: newAnnotationId(),
          style: _style,
          points: [p],
          offset: stampSource.beginStroke(p),
        );
        _drag = _DragKind.draw;
        _dragStart = p;
        notifyListeners();
      case ToolType.ocr || ToolType.qr:
        commitTextEditing();
        _draft = ShapeAnnotation(
          id: newAnnotationId(),
          style: _ocrDraftStyle,
          kind: ShapeKind.rect,
          start: p,
          end: p,
        );
        _drag = _DragKind.draw;
        _dragStart = p;
        notifyListeners();
    }
  }

  void _selectAt(Offset p) {
    commitTextEditing();
    final tolerance = _tolerance();
    final current = selected;
    if (current != null) {
      final handles = current.handles;
      for (var i = 0; i < handles.length; i++) {
        if ((handles[i] - p).distance <= tolerance * 1.5) {
          _drag = _DragKind.handle;
          _dragHandle = i;
          _dragStart = p;
          _dragOriginal = current;
          _preDragSnapshot = List.of(_annotations);
          return;
        }
      }
      final rotate = current.rotatable
          ? current.rotationHandle(rotateHandleDistance)
          : null;
      if (rotate != null && (rotate - p).distance <= tolerance * 1.5) {
        _drag = _DragKind.rotate;
        _dragStart = p;
        _dragOriginal = current;
        _dragPivot = current.pivot;
        _dragAngle0 = (p - current.pivot).direction;
        _preDragSnapshot = List.of(_annotations);
        return;
      }
    }
    // Topmost annotation wins.
    for (final a in _annotations.reversed) {
      if (a.hitTest(p, tolerance)) {
        _selectedId = a.id;
        _style = a.style;
        _drag = _DragKind.move;
        _dragStart = p;
        _dragOriginal = a;
        _preDragSnapshot = List.of(_annotations);
        notifyListeners();
        return;
      }
    }
    _selectedId = null;
    notifyListeners();
  }

  void pointerMove(Offset p, {bool shift = false}) {
    if (_drag == null || _dragStart == null) return;
    switch (_drag!) {
      case _DragKind.crop:
        _cropPointerMove(p, shift);
      case _DragKind.draw:
        final draft = _draft;
        if (draft is ShapeAnnotation) {
          _draft = draft.copyWith(
            end: shift ? _constrain(draft.start, p, draft.isLinear) : p,
          );
        } else if (draft is StrokeAnnotation) {
          if ((draft.points.last - p).distance >= 1.5) {
            _draft = draft.appended(p);
          }
        } else if (draft is StampAnnotation) {
          // Sparser points for a big brush keep the path (and the mask
          // stroke) cheap; the brush overlaps itself anyway.
          final spacing = math.max(1.5, draft.style.brushSize / 20);
          if ((draft.points.last - p).distance >= spacing) {
            _draft = draft.appended(p);
          }
        }
      case _DragKind.move:
        final original = _dragOriginal!;
        _replace(original.translated(p - _dragStart!));
      case _DragKind.handle:
        final original = _dragOriginal!;
        var target = p;
        if (shift && original is ShapeAnnotation) {
          final anchor = original.isLinear
              ? (_dragHandle == 0 ? original.end : original.start)
              : original.handles[(_dragHandle + 2) % 4];
          target = _constrain(
            anchor,
            p,
            original.isLinear,
            angle: original.rotation,
          );
        }
        if (shift && original is StrokeAnnotation) {
          target = original.proportionalHandleTarget(_dragHandle, p);
        }
        final resized = original.withHandle(_dragHandle, target);
        _replace(resized);
        // Resizing text changes its font size: keep the properties bar in
        // step, or its slider would show (and re-apply) the old size.
        if (resized is TextAnnotation) _style = resized.style;
      case _DragKind.rotate:
        final original = _dragOriginal!;
        var delta = (p - _dragPivot!).direction - _dragAngle0;
        if (shift) {
          // Snap the *resulting* angle to 15° steps.
          const step = math.pi / 12;
          final target = original.rotation + delta;
          delta = (target / step).round() * step - original.rotation;
        }
        _replace(original.rotatedBy(delta));
    }
    notifyListeners();
  }

  void pointerUp(Offset p) {
    if (_drag == null) return;
    switch (_drag!) {
      case _DragKind.crop:
        _cropPointerUp(p);
      case _DragKind.draw:
        var draft = _draft;
        _draft = null;
        if (draft is StampAnnotation && (draft.points.last - p).distance > 0) {
          draft = draft.appended(p); // the stroke ends where the pointer did
        }
        if (draft != null && !draft.isDegenerate) {
          if ((_tool == ToolType.ocr || _tool == ToolType.qr) &&
              draft is ShapeAnnotation) {
            // Not an annotation: report the region and leave nothing behind.
            (_tool == ToolType.qr ? onQrRegion : onOcrRegion)?.call(draft.rect);
          } else {
            _pushHistory();
            _annotations = [..._annotations, draft];
          }
        }
      case _DragKind.move:
      case _DragKind.handle:
      case _DragKind.rotate:
        final original = _dragOriginal;
        final now = selected;
        if (original != null &&
            now != null &&
            !identical(original, now) &&
            _preDragSnapshot != null) {
          _pushHistory(_preDragSnapshot);
        }
    }
    _drag = null;
    _dragStart = null;
    _dragOriginal = null;
    _dragHandle = -1;
    _dragPivot = null;
    _preDragSnapshot = null;
    notifyListeners();
  }

  /// Shift constraint: 45° increments for lines, squares for boxes. A box
  /// rotated by [angle] is squared in its own axes, not the screen's.
  Offset _constrain(Offset anchor, Offset p, bool linear, {double angle = 0}) {
    final d = p - anchor;
    if (linear) {
      final direction = math.atan2(d.dy, d.dx);
      final snapped = (direction / (math.pi / 4)).round() * (math.pi / 4);
      final length = d.distance;
      return anchor + Offset(math.cos(snapped), math.sin(snapped)) * length;
    }
    final local = rotatePoint(p, anchor, -angle) - anchor;
    final side = math.max(local.dx.abs(), local.dy.abs());
    final squared = Offset(side * local.dx.sign, side * local.dy.sign);
    return rotatePoint(anchor + squared, anchor, angle);
  }

  /// Handles under [p] for the selected annotation (used for cursor feedback).
  bool isOverHandle(Offset p) {
    final current = selected;
    if (current == null) return false;
    final tolerance = _tolerance() * 1.5;
    return current.handles.any((h) => (h - p).distance <= tolerance);
  }

  /// Distance (image pixels) from the selection's top edge to its rotation
  /// handle: a fixed on-screen distance, whatever the zoom.
  double get rotateHandleDistance =>
      rotationHandleScreenDistance / math.max(zoom, 0.01);

  bool isOverRotationHandle(Offset p) {
    final current = selected;
    if (current == null || !current.rotatable) return false;
    return (current.rotationHandle(rotateHandleDistance) - p).distance <=
        _tolerance() * 1.5;
  }

  bool isOverAnnotation(Offset p) {
    final tolerance = _tolerance();
    return _annotations.any((a) => a.hitTest(p, tolerance));
  }

  // ---------------------------------------------------------------------------
  // Crop
  // ---------------------------------------------------------------------------

  /// Rect of the crop in progress with a ratio lock: the preset's ratio, or —
  /// with Shift held and no preset — the ratio the rect had when the drag
  /// began.
  double? _cropLockRatio(Rect origin, bool shift) {
    final preset = _cropRatio.value(imageSize);
    if (preset != null) return preset;
    if (shift && origin.height > 0) return origin.width / origin.height;
    return null;
  }

  void _cropPointerDown(Offset p) {
    final rect = _cropRect;
    _drag = _DragKind.crop;
    _dragStart = p;
    if (rect == null) {
      // Armed: this drag draws the first rectangle.
      _cropOrigin = null;
      _cropAction = _CropAction.create;
      return;
    }
    _cropOrigin = rect;
    // Handles first (8 on-screen px around each), then the inside (move);
    // anywhere else starts a new rectangle.
    final handle = hitCropHandle(rect, p, _cropTolerance);
    if (handle != null) {
      _cropAction = _CropAction.resize;
      _cropHandle = handle;
    } else if (rect.contains(p)) {
      _cropAction = _CropAction.move;
    } else {
      _cropAction = _CropAction.create;
    }
  }

  void _cropPointerMove(Offset p, bool shift) {
    final origin = _cropOrigin;
    final start = _dragStart;
    if (start == null) return;
    // The first rectangle of an armed tool has no previous rect (origin).
    if (origin == null && _cropAction != _CropAction.create) return;
    switch (_cropAction) {
      case _CropAction.move:
        _cropRect = moveCropRect(origin!, p - start, imageSize);
      case _CropAction.resize:
        _cropRect = resizeCropRect(
          rect: origin!,
          handle: _cropHandle!,
          pointer: p,
          bounds: imageSize,
          ratio: _cropLockRatio(origin, shift),
        );
      case _CropAction.create:
        final drag = cropRectFromDrag(
          start,
          p,
          imageSize,
          ratio: origin == null
              ? _cropRatio.value(imageSize)
              : _cropLockRatio(origin, shift),
        );
        // Armed: the rectangle (and with it the options bar) shows up once
        // the drag is big enough to count.
        _cropRect =
            origin == null &&
                (drag.width < minCropSize || drag.height < minCropSize)
            ? null
            : drag;
    }
  }

  void _cropPointerUp(Offset p) {
    final origin = _cropOrigin;
    final rect = _cropRect;
    // A click or a sliver of a drag is not a new rectangle: keep the old one.
    if (_cropAction == _CropAction.create &&
        origin != null &&
        rect != null &&
        (rect.width < minCropSize || rect.height < minCropSize)) {
      _cropRect = origin;
    }
    _cropOrigin = null;
    _cropHandle = null;
  }

  /// Picks an aspect preset and re-fits the current rect to it (largest rect
  /// of that ratio inside it, around its center).
  void setCropRatio(CropRatio ratio) {
    _cropRatio = ratio;
    final rect = _cropRect;
    final value = ratio.value(imageSize);
    if (rect != null && value != null) {
      _cropRect = fitRectToRatio(rect, value, imageSize);
    }
    notifyListeners();
  }

  /// Sets the crop rect directly (debug server); clamped to the image.
  void setCropRect(Rect rect) {
    if (_cropRect == null) return;
    _cropRect = clampCropRect(rect, imageSize);
    notifyListeners();
  }

  void _clearCrop() {
    _cropRect = null;
    _cropOrigin = null;
    _cropHandle = null;
    // A crop cancelled mid-drag (undo/redo shortcut) must not let the next
    // pointerMove resurrect the rect.
    _drag = null;
  }

  /// Leaves the crop tool without changing the image; back to the previous
  /// tool.
  void cancelCrop() {
    if (_tool != ToolType.crop) return;
    _clearCrop();
    _tool = _toolBeforeCrop;
    if (_tool != ToolType.select) _selectedId = null;
    notifyListeners();
    onToolSettingsChanged?.call();
  }

  /// Cuts the image to the crop rect. Annotations move with the image
  /// ([annotationsAfterCrop]); undo brings back both. The tool returns to the
  /// previous one. A rect covering the whole image just cancels.
  Future<bool> applyCrop() async {
    final rect = _cropRect;
    if (rect == null || _applyingCrop) return false;
    commitTextEditing();
    if (rect == wholeImageRect(imageSize)) {
      cancelCrop();
      return false;
    }
    _applyingCrop = true;
    try {
      final cropped = await ExportService.crop(_image, rect);
      // The editor may have been torn down, or the crop abandoned, while the
      // raster thread worked.
      if (_disposed || _cropRect == null) {
        cropped.dispose();
        return false;
      }
      _pushHistory();
      _owned.add(cropped);
      _image = cropped;
      _annotations = annotationsAfterCrop(_annotations, rect);
      _selectedId = null;
      _draft = null;
      stampSource.clear();
      _clearCrop();
      _tool = _toolBeforeCrop;
      fitRequested = true;
      notifyListeners();
      onToolSettingsChanged?.call();
      return true;
    } finally {
      _applyingCrop = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Text editing
  // ---------------------------------------------------------------------------

  void _startText(Offset p) {
    commitTextEditing();
    final tolerance = _tolerance();
    for (final a in _annotations.reversed) {
      if (a is TextAnnotation && a.hitTest(p, tolerance)) {
        beginTextEdit(a);
        return;
      }
    }
    _editingText = TextAnnotation(
      id: newAnnotationId(),
      style: _style,
      position: p,
      text: '',
    );
    _editingIsNew = true;
    _selectedId = null;
    notifyListeners();
  }

  void beginTextEdit(TextAnnotation annotation) {
    commitTextEditing();
    _editingText = annotation;
    _editingIsNew = false;
    _style = annotation.style;
    _selectedId = null;
    _tool = ToolType.text;
    notifyListeners();
  }

  void updateEditingText(String text) {
    final editing = _editingText;
    if (editing == null) return;
    _editingText = editing.copyWith(text: text);
  }

  void commitTextEditing() {
    final editing = _editingText;
    if (editing == null) return;
    _editingText = null;
    if (editing.text.trim().isEmpty) {
      if (!_editingIsNew) {
        _pushHistory();
        _annotations = _annotations.where((a) => a.id != editing.id).toList();
      }
    } else if (_editingIsNew) {
      _pushHistory();
      _annotations = [..._annotations, editing];
    } else {
      _pushHistory();
      _replace(editing);
    }
    _editingIsNew = false;
    notifyListeners();
  }

  void cancelTextEditing() {
    if (_editingText == null) return;
    _editingText = null;
    _editingIsNew = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Zoom
  // ---------------------------------------------------------------------------

  double? _fitScale;

  /// True while the view is still at the scale [fitTo] last chose — i.e. the
  /// user hasn't zoomed since — so a window resize should re-fit it.
  bool get isFitted => _fitScale != null && (zoom - _fitScale!).abs() < 1e-3;

  void fitTo(Size viewport, {double padding = 48}) {
    if (viewport.isEmpty) return;
    final scale = math
        .min(
          (viewport.width - padding * 2) / image.width,
          (viewport.height - padding * 2) / image.height,
        )
        .clamp(0.02, 1.0);
    _setZoom(scale, viewport);
    _fitScale = zoom;
    fitRequested = false;
  }

  void actualSize(Size viewport) => _setZoom(1.0, viewport);

  void zoomBy(double factor, Size viewport) {
    final target = (zoom * factor).clamp(0.05, 8.0);
    final center = Offset(viewport.width / 2, viewport.height / 2);
    final scene = transformation.toScene(center);
    final matrix = Matrix4.identity()
      ..translateByDouble(
        center.dx - scene.dx * target,
        center.dy - scene.dy * target,
        0,
        1,
      )
      ..scaleByDouble(target, target, target, 1);
    transformation.value = matrix;
    notifyListeners();
  }

  void _setZoom(double scale, Size viewport) {
    final dx = (viewport.width - image.width * scale) / 2;
    final dy = (viewport.height - image.height * scale) / 2;
    transformation.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // The images created by crops; the document image is not ours.
    for (final image in _owned) {
      image.dispose();
    }
    _owned.clear();
    transformation.dispose();
    hover.dispose();
    altHeld.dispose();
    super.dispose();
  }
}
