import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import 'native_bridge.dart';

/// Recognizes text in a screenshot.
///
/// macOS/Windows go through the native `shoshot/native` channel (Vision /
/// Windows.Media.Ocr). Linux has no comparable OS-bundled API, so it shells
/// out to `tesseract` if it's on `$PATH` — the same "ask an external tool"
/// pattern [CaptureService] already uses for Wayland screenshots.
class OcrService {
  OcrService(this._native, {this._appLanguage});

  final NativeBridge _native;

  /// The language the user picked for the app, if any. A Portuguese app on an
  /// English-locale desktop is the common case where the OS language alone
  /// would leave tesseract reading Portuguese text with the English model.
  final AppLanguage Function()? _appLanguage;

  /// Returns the recognized text, or null if none was found / recognition
  /// isn't available on this platform.
  Future<String?> recognize(Uint8List png) async {
    if (Platform.isLinux) {
      final viaTesseract = await _recognizeWithTesseract(png);
      if (viaTesseract != null) return viaTesseract;
    }
    return _native.recognizeText(png);
  }

  Future<String?> _recognizeWithTesseract(Uint8List png) async {
    final tmp = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final inputPath = '${tmp.path}/shoshot_ocr_$stamp.png';
    final input = File(inputPath);
    try {
      await input.writeAsBytes(png, flush: true);
      final languages = await _tesseractLanguages();
      // `stdout` as the output base tells tesseract to print the result
      // instead of writing a `.txt` file. `--psm 3` (automatic layout) copes
      // with the scattered blocks/columns screenshots tend to have.
      final result = await Process.run('tesseract', [
        inputPath,
        'stdout',
        if (languages.isNotEmpty) ...['-l', languages],
        '--psm',
        '3',
      ]);
      if (result.exitCode != 0) return null;
      final text = (result.stdout as String).trim();
      return text.isEmpty ? null : text;
    } on ProcessException {
      // tesseract isn't installed; fall back to the native channel.
      return null;
    } catch (error) {
      debugPrint('tesseract OCR failed: $error');
      return null;
    } finally {
      if (await input.exists()) await input.delete();
    }
  }

  Set<String>? _installedLanguages;

  /// tesseract only reads English unless told otherwise, which drops accents
  /// (Portuguese "não" comes out as "nao", "ç" as "¢"). Use the app's language
  /// and the OS language plus English, limited to the traineddata packs
  /// actually installed (`tesseract-ocr-por`, …). Measured on a Portuguese
  /// screenshot: English alone 90%, Portuguese + English 98.6% similar.
  Future<String> _tesseractLanguages() async {
    final installed = _installedLanguages ??= await _listInstalledLanguages();
    final app = switch (_appLanguage?.call()) {
      AppLanguage.portuguese => 'por',
      AppLanguage.english => 'eng',
      _ => null,
    };
    final system = _iso639_2[Platform.localeName.split(RegExp('[_.-]')).first];
    return chooseTesseractLanguages(
      installed: installed,
      app: app,
      system: system,
    );
  }

  Future<Set<String>> _listInstalledLanguages() async {
    final installed = <String>{};
    try {
      final result = await Process.run('tesseract', ['--list-langs']);
      // First line is a header ("List of available languages in …").
      installed.addAll(
        (result.stdout as String).split('\n').skip(1).map((l) => l.trim()),
      );
    } catch (_) {}
    return installed;
  }
}

const _iso639_2 = {
  'pt': 'por',
  'en': 'eng',
  'es': 'spa',
  'fr': 'fra',
  'de': 'deu',
  'it': 'ita',
  'nl': 'nld',
  'pl': 'pol',
  'ru': 'rus',
  'ja': 'jpn',
  'zh': 'chi_sim',
  'ko': 'kor',
};

/// The tesseract `-l` value: the app's language, the OS language and English,
/// limited to the [installed] packs; then any other known pack that is
/// installed (a Portuguese pack on an English desktop is a signal), at most
/// three languages in all — more models cost time and start to cost accuracy.
/// Empty when nothing usable is installed.
@visibleForTesting
String chooseTesseractLanguages({
  required Set<String> installed,
  String? app,
  String? system,
}) {
  final wanted = <String>{
    ?app,
    ?system,
    'eng',
  }.where(installed.contains).toList();
  for (final code in _iso639_2.values) {
    if (wanted.length >= 3) break;
    if (installed.contains(code) && !wanted.contains(code)) wanted.add(code);
  }
  return wanted.join('+');
}
