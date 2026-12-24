import 'package:app_alabanzas/services/foto_perfil_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reconoce el tipo por los primeros bytes', () {
    expect(tipoDeImagen([0xFF, 0xD8, 0xFF, 0xE0, 0, 16]), 'image/jpeg');
    expect(
      tipoDeImagen([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0]),
      'image/png',
    );
    expect(tipoDeImagen('GIF89a'.codeUnits), 'image/gif');
    expect(
      tipoDeImagen([...'RIFF'.codeUnits, 1, 2, 3, 4, ...'WEBP'.codeUnits]),
      'image/webp',
    );
  });

  test('devuelve null si no es una imagen conocida', () {
    expect(tipoDeImagen([]), isNull);
    expect(tipoDeImagen('<svg xmlns='.codeUnits), isNull);
  });
}
