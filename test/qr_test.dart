import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shoshot/models/qr_content.dart';
import 'package:shoshot/services/qr_service.dart';
import 'package:zxing2/qrcode.dart';

/// Draws [texts] side by side (a [gap] of white between them) as QR codes of
/// [scale] px per module with a 4-module quiet zone. [invert] draws light
/// modules on a dark background.
QrInput _render(
  List<String> texts, {
  int scale = 5,
  int gap = 20,
  bool invert = false,
}) {
  final codes = [
    for (final t in texts)
      Encoder.encode(
        t,
        ErrorCorrectionLevel.m,
        hints: EncodeHints()
          ..put(EncodeHintType.characterSet, CharacterSetECI.UTF8),
      ),
  ];
  const quiet = 4;
  final sizes = [for (final c in codes) (c.matrix!.width + 2 * quiet) * scale];
  final width = sizes.fold<int>(0, (a, b) => a + b) + gap * (texts.length + 1);
  final height = sizes.reduce((a, b) => a > b ? a : b) + 2 * gap;
  final rgba = Uint8List(width * height * 4);
  final light = invert ? 0 : 255;
  final dark = invert ? 255 : 0;
  for (var i = 0; i < width * height; i++) {
    rgba[i * 4] = rgba[i * 4 + 1] = rgba[i * 4 + 2] = light;
    rgba[i * 4 + 3] = 255;
  }
  var x0 = gap;
  for (var k = 0; k < codes.length; k++) {
    final m = codes[k].matrix!;
    for (var my = 0; my < m.height; my++) {
      for (var mx = 0; mx < m.width; mx++) {
        if (m.get(mx, my) != 1) continue;
        for (var dy = 0; dy < scale; dy++) {
          for (var dx = 0; dx < scale; dx++) {
            final px = x0 + (mx + quiet) * scale + dx;
            final py = gap + (my + quiet) * scale + dy;
            final o = (py * width + px) * 4;
            rgba[o] = rgba[o + 1] = rgba[o + 2] = dark;
          }
        }
      }
    }
    x0 += sizes[k] + gap;
  }
  return QrInput(width, height, rgba);
}

void main() {
  group('decodeQrCodes', () {
    test('reads a single code', () {
      expect(decodeQrCodes(_render(['https://showshot.rafaelwms.com'])), [
        'https://showshot.rafaelwms.com',
      ]);
    });

    test('reads plain text, accents included', () {
      expect(decodeQrCodes(_render(['Olá, Show Shot! 123'])), [
        'Olá, Show Shot! 123',
      ]);
    });

    test('reads a light-on-dark (inverted) code', () {
      expect(decodeQrCodes(_render(['inverted'], invert: true)), ['inverted']);
    });

    test('finds every code when there are several', () {
      final codes = ['https://a.example/one', 'second', 'WIFI:S:net;P:pw;;'];
      expect(decodeQrCodes(_render(codes)).toSet(), codes.toSet());
    });

    test('returns nothing for an image without a code', () {
      final blank = QrInput(
        200,
        200,
        Uint8List(200 * 200 * 4)..fillRange(0, 200 * 200 * 4, 255),
      );
      expect(decodeQrCodes(blank), isEmpty);
    });

    test('a small code (2 px per module) still reads', () {
      expect(decodeQrCodes(_render(['small'], scale: 2, gap: 10)), ['small']);
    });
  });

  group('real screenshot', () {
    // Two side-by-side QR codes on a web page, 1912x501 as selected on a
    // Linux desktop. The reader alone found nothing on it (it picks the wrong
    // finder patterns when several codes are in view); tiles fix that.
    testWidgets('two codes in a wide region are both read', (tester) async {
      final bytes = File('test/fixtures/two_qr_codes_screen.png')
          .readAsBytesSync();
      final input = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        return QrInput(
          frame.image.width,
          frame.image.height,
          data!.buffer.asUint8List(),
        );
      });
      expect(input!.width, greaterThan(1800));
      expect(decodeQrCodes(input).toSet(), {
        'https://go.nanourls.com/download',
        'https://go.nanourls.com/app-store',
      });
    });
  });

  group('linkOf', () {
    test('accepts http and https', () {
      expect(linkOf('https://example.com/a?b=1'), isNotNull);
      expect(linkOf('  http://example.com  '), isNotNull);
      expect(linkOf('HTTPS://Example.com'), isNotNull);
    });

    test('rejects everything else', () {
      for (final text in [
        '',
        'hello',
        'example.com',
        'mailto:a@b.com',
        'tel:+5511999999999',
        'WIFI:S:net;P:pw;;',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'ftp://example.com',
        'https://',
        'https://example.com and more',
      ]) {
        expect(linkOf(text), isNull, reason: text);
      }
    });
  });

  group('QrDecision', () {
    test('nothing, plain text, links and several codes', () {
      expect(QrDecision.of(const []), isA<QrNone>());
      expect(QrDecision.of(const ['hello']), isA<QrCopy>());
      expect(QrDecision.of(const ['https://a.com']), isA<QrAsk>());
      expect(QrDecision.of(const ['a', 'b']), isA<QrAsk>());
    });
  });
}
