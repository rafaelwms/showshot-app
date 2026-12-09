import 'dart:ui' as ui;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:zxing2/qrcode.dart';

/// Reads QR codes from an image. Pure Dart (zxing2), so it behaves the same
/// on macOS, Windows and Linux and needs no OS permission.
class QrService {
  const QrService();

  /// The text of every QR code found in [image] (left untouched, the caller
  /// still owns it). Decoding runs off the UI isolate.
  Future<List<String>> readAll(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return const [];
    return compute(
      decodeQrCodes,
      QrInput(image.width, image.height, data.buffer.asUint8List()),
    );
  }
}

/// Straight RGBA pixels, [width] x [height].
class QrInput {
  const QrInput(this.width, this.height, this.rgba);
  final int width;
  final int height;
  final Uint8List rgba;
}

/// Most codes looked for in one region; each pass hides the one it found.
const _maxCodes = 8;

/// Every QR code in [input], in the order found, without duplicates.
///
/// The reader returns one code per pass, so after each hit the code's area is
/// painted white and the image is read again until nothing more turns up.
@visibleForTesting
List<String> decodeQrCodes(QrInput input) {
  final w = input.width;
  final h = input.height;
  final pixels = Int32List(w * h);
  final rgba = input.rgba;
  for (var i = 0; i < pixels.length; i++) {
    final o = i * 4;
    pixels[i] =
        (0xFF << 24) | (rgba[o] << 16) | (rgba[o + 1] << 8) | rgba[o + 2];
  }

  final found = <String>[];
  for (var pass = 0; pass < _maxCodes; pass++) {
    final result = _decodeOnce(w, h, pixels);
    if (result == null) break;
    final text = _textOf(result);
    if (text.isNotEmpty && !found.contains(text)) found.add(text);
    if (!_hide(pixels, w, h, result)) break;
  }
  return found;
}

/// The code's text. zxing2 decodes byte segments through a signed `Int8List`,
/// which turns every non-ASCII UTF-8 byte into U+FFFD ("Olá" -> "Ol��"), so
/// when that happened the bytes are decoded again here: UTF-8 first (what
/// phones and generators write), Latin-1 when they aren't valid UTF-8.
String _textOf(Result result) {
  final text = result.text;
  if (!text.contains('\uFFFD')) return text;
  final segments = result.resultMetadata[ResultMetadataType.byteSegments];
  if (segments is! List) return text;
  final bytes = <int>[
    for (final segment in segments)
      if (segment is List<int>)
        for (final byte in segment) byte & 0xFF,
  ];
  if (bytes.isEmpty) return text;
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

Result? _decodeOnce(int w, int h, Int32List pixels) {
  final source = RGBLuminanceSource(w, h, pixels);
  // Dark-on-light first, then light-on-dark (inverted) codes.
  return _try(source) ?? _try(InvertedLuminanceSource(source));
}

Result? _try(LuminanceSource source) {
  try {
    return QRCodeReader().decode(
      BinaryBitmap(HybridBinarizer(source)),
      hints: DecodeHints()..put(DecodeHintType.tryHarder),
    );
  } on Object {
    // NotFound / checksum / format: no readable code here.
    return null;
  }
}

/// Paints the area of [result] white. False when it has no usable points (the
/// same code would just be found again).
bool _hide(Int32List pixels, int w, int h, Result result) {
  final points = result.resultPoints;
  if (points.length < 3) return false;
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (final p in points) {
    minX = minX < p.x ? minX : p.x;
    maxX = maxX > p.x ? maxX : p.x;
    minY = minY < p.y ? minY : p.y;
    maxY = maxY > p.y ? maxY : p.y;
  }
  // The points are the finder-pattern centres, 3.5 modules inside the code's
  // edge: grow the box by a share of its size so the whole code (and its
  // quiet zone) is covered.
  final margin =
      ((maxX - minX) > (maxY - minY) ? (maxX - minX) : (maxY - minY)) * 0.22 +
      4;
  final x0 = (minX - margin).floor().clamp(0, w);
  final y0 = (minY - margin).floor().clamp(0, h);
  final x1 = (maxX + margin).ceil().clamp(0, w);
  final y1 = (maxY + margin).ceil().clamp(0, h);
  if (x1 <= x0 || y1 <= y0) return false;
  for (var y = y0; y < y1; y++) {
    pixels.fillRange(y * w + x0, y * w + x1, 0xFFFFFFFF);
  }
  return true;
}
