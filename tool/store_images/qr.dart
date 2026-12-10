import 'package:zxing2/qrcode.dart';

void main(List<String> args) {
  final code = Encoder.encode(args[0], ErrorCorrectionLevel.m);
  final m = code.matrix!;
  for (var y = 0; y < m.height; y++) {
    print(List.generate(m.width, (x) => m.get(x, y) == 1 ? '1' : '0').join());
  }
}
