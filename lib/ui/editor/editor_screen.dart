import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_icons.dart';
import '../../core/app_scope.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../debug/debug_server.dart';
import '../../flow/capture_flow.dart';
import '../../models/annotation.dart';
import '../../models/qr_content.dart';
import '../../models/tool_memory.dart';
import '../../services/export_service.dart';
import '../../services/notification_service.dart';
import '../../services/settings_service.dart';
import '../widgets/common.dart';
import '../widgets/cursor_compat.dart';
import '../widgets/qr_dialog.dart';
import 'crop_cursors.dart';
import 'editor_canvas.dart';
import 'editor_controller.dart';
import 'editor_panels.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  EditorController? _controller;
  final _focusNode = FocusNode();
  final _viewportKey = GlobalKey();
  bool _fitted = false;
  Size? _lastViewport;
  bool _busy = false;
  bool _wasEditingText = false;

  // "Remember tool settings": debounced persistence of tool + style.
  static const _rememberDelay = Duration(milliseconds: 300);
  Timer? _rememberTimer;
  SettingsService? _settingsService;

  /// Persists the current tool/style right away and returns the memory the
  /// next editor should start from. No-op (returns the stored memory) when
  /// the option is off or nothing explicit changed since the last write.
  /// Called by the debounce timer, on document replacement and on dispose.
  ToolMemory? _flushToolMemory() {
    final pending = _rememberTimer != null;
    _rememberTimer?.cancel();
    _rememberTimer = null;
    final controller = _controller;
    final service = _settingsService;
    if (service == null) return null;
    final current = service.settings;
    if (!current.rememberTools) return null;
    // Only explicit changes (setTool/setStyle schedule the timer) are saved;
    // rememberedStyle ignores style syncs from selecting an annotation.
    if (controller == null || !pending) return current.toolMemory;
    final next = ToolMemory.capture(
      previous: current.toolMemory,
      tool: controller.tool,
      style: controller.rememberedStyle,
      pixelRatio: controller.pixelRatio,
    );
    if (next.sameAs(current.toolMemory)) return next;
    // Deferred: this can run while the widget tree is being built/torn down
    // (didChangeDependencies, dispose), and SettingsService notifies
    // listeners (Home/Settings ListenableBuilders) synchronously. Callers that
    // need the value now use the returned memory instead of re-reading prefs.
    Future.microtask(() {
      service.update((s) {
        return s.rememberTools ? s.copyWith(toolMemory: next) : s;
      });
    });
    return next;
  }

  void _scheduleToolMemory() {
    if (_settingsService?.settings.rememberTools != true) return;
    _rememberTimer?.cancel();
    _rememberTimer = Timer(_rememberDelay, _flushToolMemory);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    _settingsService = services.settings;
    final document = services.flow.document;
    if (document != null &&
        (_controller == null || _controller!.documentImage != document.image)) {
      final memory = _flushToolMemory();
      _controller?.dispose();
      _controller = EditorController(
        image: document.image,
        pixelRatio: document.pixelRatio,
        onOcrRegion: (rect) => _extractTextInRegion(rect),
        onQrRegion: (rect) => _readQrInRegion(rect),
        onToolSettingsChanged: _scheduleToolMemory,
        initialTool: memory?.toolType,
        initialStyle: memory?.toStyle(document.pixelRatio),
      );
      DebugHooks.editor = _controller;
      DebugHooks.editorAction = (action) => switch (action) {
        'copy' => _copy(),
        'discard' => _discard(),
        'saveAs' => _save(forceDialog: true),
        'extractText' => _extractText(),
        'readQr' => _readQr(),
        _ => _save(),
      };
      _fitted = false;
      _lastViewport = null;
      if (document.autoSave) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _save(forceDialog: true),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
  }

  /// Tracks Alt (Option) for the clone stamp's source target; never consumes
  /// the event.
  bool _onHardwareKey(KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight) {
      _controller?.setAltHeld(HardwareKeyboard.instance.isAltPressed);
    }
    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _flushToolMemory();
    if (DebugHooks.editor == _controller) {
      DebugHooks.editor = null;
      DebugHooks.editorAction = null;
    }
    _controller?.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Size get _viewportSize =>
      _viewportKey.currentContext?.size ?? const Size(800, 600);

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<ui.Image> _renderFinal() async {
    final controller = _controller!;
    controller.commitTextEditing();
    return ExportService.render(controller.image, controller.exportable);
  }

  Future<void> _copy() async {
    if (_busy) return;
    setState(() => _busy = true);
    final services = AppScope.of(context);
    try {
      final image = await _renderFinal();
      final ok = await services.export.copyToClipboard(image);
      image.dispose();
      if (!mounted) return;
      final message = FlowMessage(
        ok ? FlowMessageKind.copied : FlowMessageKind.saveFailed,
      );
      final delivered = await _announce(message);
      if (ok) {
        // A notification already said it; otherwise Home's toast repeats the
        // in-editor one for the moment the editor is closing.
        if (!delivered) {
          await Future<void>.delayed(const Duration(milliseconds: 700));
        }
        await services.flow.closeEditor(message: delivered ? null : message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Unlike copy/save, this doesn't close the editor — recognizing text is
  /// non-destructive and the user likely wants to keep editing afterwards.
  Future<void> _extractText() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final image = await _renderFinal();
      await _recognizeAndCopy(image);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Same as [_extractText], but only for the region the user dragged with
  /// the OCR tool (`ToolType.ocr`, wired via `EditorController.onOcrRegion`).
  Future<void> _extractTextInRegion(Rect rect) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final full = await _renderFinal();
      final cropped = await ExportService.crop(full, rect);
      full.dispose();
      await _recognizeAndCopy(cropped);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Reads the QR codes in the whole canvas. Non-destructive like OCR: the
  /// editor stays open.
  Future<void> _readQr() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _readQrIn(await _renderFinal());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Same, for the region dragged with the QR tool (`ToolType.qr`).
  Future<void> _readQrInRegion(Rect rect) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final full = await _renderFinal();
      final cropped = await ExportService.crop(full, rect);
      full.dispose();
      await _readQrIn(cropped);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Disposes [image]. Nothing found / plain text are reported like OCR; a
  /// link or several codes open the question dialog.
  Future<void> _readQrIn(ui.Image image) async {
    final services = AppScope.of(context);
    final codes = await services.flow.qr.readAll(image);
    image.dispose();
    if (!mounted) return;
    switch (QrDecision.of(codes)) {
      case QrNone():
        await _announce(const FlowMessage(FlowMessageKind.noQrFound));
      case QrCopy(:final text):
        await Clipboard.setData(ClipboardData(text: text));
        if (!mounted) return;
        await _announce(const FlowMessage(FlowMessageKind.qrCopied));
      case QrAsk(:final codes):
        await showQrResults(context, codes);
    }
  }

  /// Disposes [image]. Assumes the caller already guarded on `_busy`.
  Future<void> _recognizeAndCopy(ui.Image image) async {
    final services = AppScope.of(context);
    final png = await ExportService.encodePng(image);
    image.dispose();
    final text = await services.ocr.recognize(png);
    if (!mounted) return;
    if (text == null) {
      await _announce(const FlowMessage(FlowMessageKind.noTextFound));
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    await _announce(const FlowMessage(FlowMessageKind.textCopied));
  }

  Future<void> _save({bool forceDialog = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final services = AppScope.of(context);
    try {
      final image = await _renderFinal();
      final path = await services.export.save(
        image,
        services.settings.settings,
        forceDialog: forceDialog,
      );
      if (path != null) {
        await services.settings.addRecentFile(path);
        if (services.settings.settings.copyAfterSave) {
          await services.export.copyToClipboard(image);
        }
      }
      image.dispose();
      if (!mounted || path == null) return;
      final message = FlowMessage(FlowMessageKind.saved, path: path);
      final delivered = await _announce(message);
      if (!delivered) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
      await services.flow.closeEditor(message: delivered ? null : message);
    } catch (error) {
      if (mounted) {
        await _announce(const FlowMessage(FlowMessageKind.saveFailed));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discard() async {
    final controller = _controller!;
    final strings = Strings.of(context);
    if (controller.hasAnnotations) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.discardConfirmTitle),
          content: Text(strings.discardConfirmBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.keepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(strings.discard),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted) return;
    await AppScope.of(context).flow.closeEditor();
  }

  /// Tells the user about [message]: an OS notification when possible (true),
  /// otherwise a toast in the editor (false).
  Future<bool> _announce(FlowMessage message) async {
    final services = AppScope.of(context);
    final strings = Strings.of(context);
    if (await services.flow.notify(message)) return true;
    if (mounted) _toast(NotificationService.textFor(strings, message));
    return false;
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
      );
  }

  // ---------------------------------------------------------------------------
  // Keyboard
  // ---------------------------------------------------------------------------

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final controller = _controller;
    if (controller == null) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.space && !controller.isEditingText) {
      if (event is KeyDownEvent) controller.setSpaceHeld(true);
      if (event is KeyUpEvent) controller.setSpaceHeld(false);
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (controller.isEditingText) return KeyEventResult.ignored;

    final keyboard = HardwareKeyboard.instance;
    final command = Platform.isMacOS
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    final shift = keyboard.isShiftPressed;

    if (command) {
      if (key == LogicalKeyboardKey.keyZ) {
        shift ? controller.redo() : controller.undo();
      } else if (key == LogicalKeyboardKey.keyY) {
        controller.redo();
      } else if (key == LogicalKeyboardKey.keyC) {
        _copy();
      } else if (key == LogicalKeyboardKey.keyS) {
        _save(forceDialog: shift);
      } else if (key == LogicalKeyboardKey.keyT) {
        _extractText();
      } else if (key == LogicalKeyboardKey.equal ||
          key == LogicalKeyboardKey.add) {
        controller.zoomBy(1.25, _viewportSize);
      } else if (key == LogicalKeyboardKey.minus) {
        controller.zoomBy(0.8, _viewportSize);
      } else if (key == LogicalKeyboardKey.digit0) {
        controller.fitTo(_viewportSize);
      } else if (key == LogicalKeyboardKey.digit1) {
        controller.actualSize(_viewportSize);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }

    // Crop tool: Enter applies the area, Esc cancels (or leaves the armed
    // tool, before any area was dragged).
    if (controller.tool == ToolType.crop) {
      if (controller.isCropping &&
          (key == LogicalKeyboardKey.enter ||
              key == LogicalKeyboardKey.numpadEnter)) {
        controller.applyCrop();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape) {
        controller.cancelCrop();
        return KeyEventResult.handled;
      }
    }

    if (key == LogicalKeyboardKey.escape) {
      if (controller.selectedId != null) {
        controller.selectAnnotation(null);
      } else {
        _discard();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      controller.deleteSelected();
      return KeyEventResult.handled;
    }

    final tool = switch (key) {
      LogicalKeyboardKey.keyV => ToolType.select,
      LogicalKeyboardKey.keyH => ToolType.hand,
      LogicalKeyboardKey.keyC => ToolType.crop,
      LogicalKeyboardKey.keyA => ToolType.arrow,
      LogicalKeyboardKey.keyL => ToolType.line,
      LogicalKeyboardKey.keyR => ToolType.rect,
      LogicalKeyboardKey.keyE => ToolType.ellipse,
      LogicalKeyboardKey.keyP => ToolType.pen,
      LogicalKeyboardKey.keyM => ToolType.marker,
      LogicalKeyboardKey.keyT => ToolType.text,
      LogicalKeyboardKey.keyN => ToolType.number,
      LogicalKeyboardKey.keyB => ToolType.blur,
      LogicalKeyboardKey.keyS => ToolType.stamp,
      LogicalKeyboardKey.keyO => ToolType.ocr,
      LogicalKeyboardKey.keyQ => ToolType.qr,
      _ => null,
    };
    if (tool != null) {
      controller.setTool(tool);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final strings = Strings.of(context);
    if (controller == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            // Shortcuts live on the screen's focus node; take it back once an
            // inline text editor closes.
            if (_wasEditingText && !controller.isEditingText) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && !_focusNode.hasFocus) _focusNode.requestFocus();
              });
            }
            _wasEditingText = controller.isEditingText;
            return Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.4),
                        radius: 1.4,
                        colors: [context.palette.surface, context.palette.bg],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(
                        top: WindowTitleBar.defaultHeight,
                      ),
                      child: _buildViewport(controller),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: _buildTitleBar(controller, strings),
                ),
                Positioned(
                  left: 14,
                  top: WindowTitleBar.defaultHeight + 20,
                  bottom: 84,
                  child: Center(child: ToolRail(controller: controller)),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 16,
                  child: Center(child: PropertiesBar(controller: controller)),
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: ZoomControls(
                    controller: controller,
                    viewportSize: () => _viewportSize,
                  ),
                ),
                if (_busy)
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(
                        color: Color(0x33000000),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.cyan,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTitleBar(EditorController controller, Strings strings) {
    final command = Platform.isMacOS ? '⌘' : 'Ctrl+';
    final icons = AppIcons.of(context);
    return Container(
      color: context.palette.bg.withValues(alpha: 0.85),
      child: WindowTitleBar(
        onClose: _discard,
        leading: const BrandMark(size: 20),
        title: Text(
          '${strings.editorTitle}  ·  ${controller.image.width} × ${controller.image.height}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ToolButton(
              icon: icons.undo,
              iconSize: AppIcons.buttonSize,
              tooltip: strings.undo,
              shortcut: '${command}Z',
              onPressed: controller.canUndo ? controller.undo : null,
              size: 32,
            ),
            ToolButton(
              icon: icons.redo,
              iconSize: AppIcons.buttonSize,
              tooltip: strings.redo,
              shortcut: '$command⇧Z',
              onPressed: controller.canRedo ? controller.redo : null,
              size: 32,
            ),
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              tooltip: '',
              icon: Icon(
                icons.more,
                color: context.palette.textMuted,
                size: AppIcons.menuSize,
              ),
              onSelected: (value) {
                switch (value) {
                  case 'saveAs':
                    _save(forceDialog: true);
                  case 'clear':
                    controller.clearAll();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'saveAs',
                  child: Text('${strings.saveAs}  ($command⇧S)'),
                ),
                PopupMenuItem(value: 'clear', child: Text(strings.clearAll)),
              ],
            ),
            const SizedBox(width: 6),
            GhostButton(
              label: strings.discard,
              compact: true,
              danger: true,
              onPressed: _discard,
            ),
            const SizedBox(width: 8),
            GhostButton(
              label: strings.copyToClipboard,
              icon: icons.copy,
              iconSize: AppIcons.labelButtonSize,
              compact: true,
              onPressed: _copy,
            ),
            const SizedBox(width: 8),
            AccentButton(
              label: strings.saveToFile,
              icon: icons.save,
              iconSize: AppIcons.labelButtonSize,
              compact: true,
              onPressed: () => _save(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewport(EditorController controller) {
    return LayoutBuilder(
      key: _viewportKey,
      builder: (context, constraints) {
        // Fit on first layout, and again whenever the window is resized
        // (e.g. it was maximized after opening) as long as the user hasn't
        // zoomed away from the fitted view.
        // A crop (or undoing/redoing one) changes the image size: re-fit.
        if (constraints.biggest.width > 0 && controller.fitRequested) {
          controller.fitRequested = false;
          _fitted = true;
          _lastViewport = constraints.biggest;
          final viewport = constraints.biggest;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => controller.fitTo(viewport),
          );
        } else if (constraints.biggest.width > 0 &&
            constraints.biggest != _lastViewport) {
          final refit = !_fitted || controller.isFitted;
          _fitted = true;
          _lastViewport = constraints.biggest;
          if (refit) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => controller.fitTo(constraints.biggest),
            );
          }
        }
        return Listener(
          // Two-finger trackpad scroll pans even while a drawing tool is active.
          onPointerSignal: (event) {
            if (event is PointerScrollEvent &&
                event.kind == PointerDeviceKind.trackpad &&
                !controller.panEnabled) {
              final matrix = controller.transformation.value.clone()
                ..leftTranslateByDouble(
                  -event.scrollDelta.dx,
                  -event.scrollDelta.dy,
                  0,
                  1,
                );
              controller.transformation.value = matrix;
            }
          },
          child: ClipRect(
            child: InteractiveViewer(
              transformationController: controller.transformation,
              panEnabled: controller.panEnabled,
              scaleEnabled: true,
              constrained: false,
              minScale: 0.05,
              maxScale: 8,
              boundaryMargin: const EdgeInsets.all(double.infinity),
              child: _EditorCanvas(controller: controller),
            ),
          ),
        );
      },
    );
  }
}

/// The image-sized canvas placed inside the InteractiveViewer.
class _EditorCanvas extends StatefulWidget {
  const _EditorCanvas({required this.controller});

  final EditorController controller;

  @override
  State<_EditorCanvas> createState() => _EditorCanvasState();
}

class _EditorCanvasState extends State<_EditorCanvas> {
  Offset? _hover;

  EditorController get controller => widget.controller;

  // The stamp's pointer changes with Alt (source target instead of brush).
  void _onAltChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    controller.altHeld.addListener(_onAltChanged);
  }

  @override
  void didUpdateWidget(_EditorCanvas old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.altHeld.removeListener(_onAltChanged);
      widget.controller.altHeld.addListener(_onAltChanged);
    }
  }

  @override
  void dispose() {
    controller.altHeld.removeListener(_onAltChanged);
    super.dispose();
  }

  MouseCursor _cursor(AppIcons icons) {
    if (controller.panEnabled) return SystemMouseCursors.grab;
    switch (controller.tool) {
      case ToolType.select:
        final p = _hover;
        if (p != null && controller.isOverRotationHandle(p)) {
          return SystemMouseCursors.grab;
        }
        if (p != null && controller.isOverHandle(p)) {
          return SystemMouseCursors.precise;
        }
        if (p != null && controller.isOverAnnotation(p)) {
          return SystemMouseCursors.move;
        }
        return SystemMouseCursors.basic;
      case ToolType.crop:
        // Armed (no area yet): the tool's own pointer.
        if (controller.isCropArmed) return toolCursor(ToolType.crop, icons);
        // While dragging, keep the cursor of what is being dragged.
        final dragging = controller.activeCropHandle;
        if (dragging != null) return cursorForCropHandle(dragging);
        if (controller.isMovingCrop) return SystemMouseCursors.move;
        final p = _hover;
        if (p != null) {
          final handle = controller.cropHandleAt(p);
          if (handle != null) return cursorForCropHandle(handle);
          if (controller.isInsideCrop(p)) return SystemMouseCursors.move;
        }
        return toolCursor(ToolType.crop, icons);
      case ToolType.text:
        return SystemMouseCursors.text;
      case ToolType.hand:
        return SystemMouseCursors.grab;
      case ToolType.stamp:
        // Alt: the target follows the pointer, so no second cross next to it.
        return controller.altHeld.value
            ? SystemMouseCursors.none
            : SystemMouseCursors.precise;
      default:
        return toolCursor(controller.tool, icons);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = controller.imageSize;
    final editing = controller.editingText;
    return SizedBox(
      width: size.width,
      height: size.height,
      child: MouseRegion(
        cursor: adaptCursor(_cursor(AppIcons.of(context))),
        onHover: (event) {
          if (controller.tool == ToolType.select ||
              controller.tool == ToolType.crop) {
            setState(() => _hover = event.localPosition);
          } else if (controller.tool == ToolType.stamp) {
            controller.setHover(event.localPosition);
            // Self-heals an Alt release the window never saw (focus lost).
            controller.setAltHeld(HardwareKeyboard.instance.isAltPressed);
          }
        },
        onExit: (_) => controller.setHover(null),
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (event.buttons != kPrimaryMouseButton) return;
            // Alt (Option on macOS) + click sets the clone stamp source.
            controller.pointerDown(
              event.localPosition,
              alt: HardwareKeyboard.instance.isAltPressed,
            );
          },
          onPointerMove: (event) {
            // Mouse-move hover events stop while a button is held.
            if (controller.tool == ToolType.stamp) {
              controller.setHover(event.localPosition);
            }
            controller.pointerMove(
              event.localPosition,
              shift: HardwareKeyboard.instance.isShiftPressed,
            );
          },
          onPointerUp: (event) => controller.pointerUp(event.localPosition),
          onPointerCancel: (event) => controller.pointerUp(event.localPosition),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: EditorCanvasPainter(
                      image: controller.image,
                      annotations: controller.paintable,
                      selected: controller.selected,
                      zoom: controller.zoom,
                      repaint: controller.transformation,
                    ),
                  ),
                ),
              ),
              if (controller.tool == ToolType.stamp)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: StampOverlayPainter(controller: controller),
                      ),
                    ),
                  ),
                ),
              if (controller.tool == ToolType.crop && controller.isCropping)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: CropOverlayPainter(controller: controller),
                      ),
                    ),
                  ),
                ),
              if (editing != null)
                Positioned(
                  left: editing.position.dx - 6,
                  top: editing.position.dy - 6,
                  // Rotated text is edited rotated too, around its center
                  // (which is what the finished annotation turns around).
                  child: Transform.rotate(
                    angle: editing.rotation,
                    child: _TextEditorBox(
                      key: ValueKey(editing.id),
                      annotation: editing,
                      maxWidth: (size.width - editing.position.dx + 6).clamp(
                        120.0,
                        size.width,
                      ),
                      onChanged: controller.updateEditingText,
                      onCommit: controller.commitTextEditing,
                      onCancel: controller.cancelTextEditing,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextEditorBox extends StatefulWidget {
  const _TextEditorBox({
    super.key,
    required this.annotation,
    required this.maxWidth,
    required this.onChanged,
    required this.onCommit,
    required this.onCancel,
  });

  final TextAnnotation annotation;
  final double maxWidth;
  final ValueChanged<String> onChanged;
  final VoidCallback onCommit;
  final VoidCallback onCancel;

  @override
  State<_TextEditorBox> createState() => _TextEditorBoxState();
}

class _TextEditorBoxState extends State<_TextEditorBox> {
  late final TextEditingController _text = TextEditingController(
    text: widget.annotation.text,
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) widget.onCommit();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onCancel();
      return KeyEventResult.handled;
    }
    if ((event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        !HardwareKeyboard.instance.isShiftPressed) {
      widget.onCommit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.annotation.style;
    final strings = Strings.of(context);
    return Focus(
      onKeyEvent: _onKey,
      child: Container(
        // The box's left edge is the text's anchor. A centered/right-aligned
        // line sits relative to the field's width, so a minimum width would
        // shift the text away from where the committed painter puts it.
        constraints: BoxConstraints(
          minWidth: style.textAlign == TextAlign.left ? 80 : 0,
          maxWidth: widget.maxWidth,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.cyan, width: 1.5),
          color: Colors.black.withValues(alpha: 0.15),
        ),
        child: IntrinsicWidth(
          child: TextField(
            controller: _text,
            focusNode: _focus,
            maxLines: null,
            textAlign: style.textAlign,
            cursorColor: AppColors.cyan,
            style: TextAnnotation.textStyle(style),
            decoration: InputDecoration(
              isDense: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.all(6),
              // InputDecorator measures the hint even when it's hidden; for
              // centered/right text that would widen the field past the
              // painter's width and shift the lines until commit.
              hintText:
                  style.textAlign == TextAlign.left ||
                      widget.annotation.text.isEmpty
                  ? strings.textPlaceholder
                  : null,
              hintStyle: TextAnnotation.textStyle(style.copyWith(opacity: 0.4)),
            ),
            onChanged: widget.onChanged,
          ),
        ),
      ),
    );
  }
}
