import 'package:app_alabanzas/services/chordpro/paleta_acordes.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final e in {
    'C': 'C Dm Em F G Am',
    'G': 'G Am Bm C D Em',
    'F': 'F Gm Am Bb C Dm',
    'Bb': 'Bb Cm Dm Eb F Gm',
    'Am': 'Am C Dm Em E F G',
    'F#m': 'F#m A Bm C#m C# D E'
  }.entries) {
    test('Diatónicos de ${e.key}',
        () => expect(acordesDiatonicos(e.key), e.value.split(' ')));
  }
  test('Cercanos',
      () => expect(acordesCercanos('C'), 'D E G7 F/A Bb'.split(' ')));
  test('Frecuencia y unión sin duplicados', () {
    final p = paletaPara(tono: 'C', usados: ['Dm', 'Gsus4', 'Gsus4', 'F/A']);
    expect(p.take(4), ['Gsus4', 'Dm', 'F/A', 'C']);
    expect(p.toSet().length, p.length);
  });
  const original =
      '{start_of_verse: Verso 1}\n{key: G}\n[C]Una [Am]gran [F/A]voz\n{end_of_verse}';
  test(
      'Solo corregir',
      () =>
          expect(cambiarTono(original, 'C', 'D', transponer: false), original));
  test('Transponer con bajo y modulación', () {
    final texto = cambiarTono(original, 'C', 'D', transponer: true);
    expect(texto, contains('[D]Una [Bm]gran [G/B]voz'));
    expect(ChordProParser.parse(texto).secciones.single.tonoBase, 'A');
  });
  test('Sugerencia con siete acordes', () {
    final usados = 'G D Em C G D C'.split(' ');
    expect(sugerirTono(usados, 'C'), 'G');
    expect(sugerirTono(usados, 'G'), isNull);
  });
}
