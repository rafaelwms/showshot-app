import 'package:flutter_test/flutter_test.dart';
import 'package:shoshot/services/ocr_service.dart';

void main() {
  test('an English desktop with the Portuguese pack reads Portuguese too', () {
    expect(
      chooseTesseractLanguages(installed: {'eng', 'osd', 'por'}, system: 'eng'),
      'eng+por',
    );
  });

  test('the app language comes first and only installed packs are used', () {
    expect(
      chooseTesseractLanguages(
        installed: {'eng', 'por'},
        app: 'por',
        system: 'spa',
      ),
      'por+eng',
    );
  });

  test('at most three languages', () {
    expect(
      chooseTesseractLanguages(
        installed: {'eng', 'por', 'spa', 'fra', 'deu'},
        app: 'por',
        system: 'spa',
      ).split('+'),
      ['por', 'spa', 'eng'],
    );
  });

  test('only English installed, or nothing', () {
    expect(chooseTesseractLanguages(installed: {'eng'}), 'eng');
    expect(chooseTesseractLanguages(installed: {'osd'}), '');
  });
}
