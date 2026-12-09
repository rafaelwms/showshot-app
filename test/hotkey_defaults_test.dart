import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:shoshot/models/app_settings.dart';
import 'package:shoshot/models/capture_mode.dart';

HotKey _ctrlShift(PhysicalKeyboardKey key) => HotKey(
  key: key,
  modifiers: const [HotKeyModifier.control, HotKeyModifier.shift],
);

Map<String, dynamic> _saved(Map<CaptureMode, HotKey?> keys) {
  final json = AppSettings.defaults().toJson();
  final hot = <String, dynamic>{
    for (final e in keys.entries) e.key.name: e.value?.toJson(),
  };
  json['hotKeys'] = hot;
  return json;
}

void main() {
  orderTests();
  bool is_(HotKey? k, PhysicalKeyboardKey digit) =>
      k != null &&
      k.key == digit &&
      k.modifiers!.toSet().containsAll(const [
        HotKeyModifier.control,
        HotKeyModifier.shift,
      ]);

  test('defaults: 4 all screens, 5 OCR, 6 QR code', () {
    final keys = AppSettings.defaults().hotKeys;
    expect(is_(keys[CaptureMode.area], PhysicalKeyboardKey.digit1), isTrue);
    expect(is_(keys[CaptureMode.window], PhysicalKeyboardKey.digit2), isTrue);
    expect(
      is_(keys[CaptureMode.fullScreen], PhysicalKeyboardKey.digit3),
      isTrue,
    );
    expect(
      is_(keys[CaptureMode.allScreens], PhysicalKeyboardKey.digit4),
      isTrue,
    );
    expect(is_(keys[CaptureMode.text], PhysicalKeyboardKey.digit5), isTrue);
    expect(is_(keys[CaptureMode.qr], PhysicalKeyboardKey.digit6), isTrue);
  });

  test('a 1.2.x user (OCR still on 4) follows the new defaults', () {
    final json = _saved({
      CaptureMode.area: _ctrlShift(PhysicalKeyboardKey.digit1),
      CaptureMode.text: _ctrlShift(PhysicalKeyboardKey.digit4),
    });
    final keys = AppSettings.fromJson(json).hotKeys;
    expect(is_(keys[CaptureMode.text], PhysicalKeyboardKey.digit5), isTrue);
    expect(
      is_(keys[CaptureMode.allScreens], PhysicalKeyboardKey.digit4),
      isTrue,
    );
  });

  test('a dev build with both old defaults is swapped too', () {
    final json = _saved({
      CaptureMode.text: _ctrlShift(PhysicalKeyboardKey.digit4),
      CaptureMode.allScreens: _ctrlShift(PhysicalKeyboardKey.digit5),
    });
    final keys = AppSettings.fromJson(json).hotKeys;
    expect(is_(keys[CaptureMode.text], PhysicalKeyboardKey.digit5), isTrue);
    expect(
      is_(keys[CaptureMode.allScreens], PhysicalKeyboardKey.digit4),
      isTrue,
    );
  });

  test('keys the user changed are left alone', () {
    final custom = HotKey(
      key: PhysicalKeyboardKey.keyT,
      modifiers: const [HotKeyModifier.control, HotKeyModifier.alt],
    );
    final json = _saved({
      CaptureMode.text: custom,
      CaptureMode.allScreens: _ctrlShift(PhysicalKeyboardKey.digit5),
    });
    final keys = AppSettings.fromJson(json).hotKeys;
    expect(keys[CaptureMode.text]!.key, PhysicalKeyboardKey.keyT);
    expect(
      is_(keys[CaptureMode.allScreens], PhysicalKeyboardKey.digit5),
      isTrue,
    );
  });

  test('a removed OCR shortcut stays removed', () {
    final json = _saved({CaptureMode.text: null});
    expect(AppSettings.fromJson(json).hotKeys[CaptureMode.text], isNull);
  });
}

void orderTests() {
  test('modes are declared in the order of their default shortcuts', () {
    expect(CaptureMode.values.map((m) => m.name).toList(), [
      'area',
      'window',
      'fullScreen',
      'allScreens',
      'text',
      'qr',
    ]);
  });
}
