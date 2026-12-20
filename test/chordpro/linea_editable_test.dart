import 'package:app_alabanzas/services/chordpro/linea_editable.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Índices UTF-16 y acorde final', () {
    final l = LineaEditable('maestro')
      ..colocar(AcordeEnLetra(0, 'G'), 0)
      ..colocar(AcordeEnLetra(5, 'D/F#'), 5);
    expect(l.construir().toChordPro(), '[G]maest[D/F#]ro');
    l.colocar(l.acordes.last, 4);
    expect(l.construir().toChordPro(), '[G]maes[D/F#]tro');
    expect(
        (LineaEditable('vida')..colocar(AcordeEnLetra(4, 'G'), 4))
            .construir()
            .toChordPro(),
        'vida[G]');
  });
  test('Dos filas de compases', () {
    final l = LineaEditable.soloAcordes()..repeticiones = 2;
    l.compases.addAll([
      ['Am', 'F'],
      ['G'],
      ['C'],
      ['D'],
      ['F']
    ]);
    expect(
        l.construir().toChordPro(), '| [Am] [F] | [G] | [C] | [D] | [F] | x2');
    final copia = LineaEditable.desde(l.construir());
    expect(copia.compases, l.compases);
    expect(copia.repeticiones, 2);
  });
  test('Conserva marcas no representables', () {
    expect(
        LineaEditable.desde(ChordProParser.parseLinea('[G] ([Am]) x2'))
            .conCifrado,
        isTrue);
  });
}
