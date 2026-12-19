import 'package:flutter_test/flutter_test.dart';

import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/screens/contenido/cancion_utils.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';

Cancion _cancion(String id, {DateTime? creadaEn}) {
  return Cancion(
    id: id,
    titulo: id,
    tonoOriginal: 'C',
    contenidoChordPro: '',
    creadaEn: creadaEn,
  );
}

void main() {
  group('Partes del medley', () {
    String verso(String titulo, {String tono = '', String letra = 'Voz'}) =>
        '{part: $titulo}\n{sov}\n${tono.isEmpty ? '' : '{key: $tono}\n'}$letra\n{eov}\n';
    test('Tres canciones mantienen su orden, bloques y chips', () {
      final p = armarPartesMedley(ChordProParser.parse(verso('A') + verso('B') + verso('C')),
          tonoActual: 'F');
      expect(p.map((s) => s.numero), [1, 2, 3]);
      expect(p.map((s) => s.titulo), ['A', 'B', 'C']);
      for (final s in p) {
        expect(s.tono, 'F');
        expect(s.bloques.single, isA<BloqueSeccion>());
        expect(s.chips.single.indiceBloque, 0);
        expect(s.chips.single.etiqueta, 'Verso 1');
      }
    });
    test('Las repeticiones no se acumulan entre partes', () {
      final p = armarPartesMedley(ChordProParser.parse(verso('A') + verso('A') + verso('B')));
      expect(p.map((s) => s.chips.single.conteo), [2, 1]);
    });
    test('Los tonos mayores y menores llegan transpuestos', () {
      final p = armarPartesMedley(
          ChordProParser.parse(verso('A', tono: 'G#') + verso('B', tono: 'Cm')).transponer(1));
      expect(p.map((s) => s.tono), ['A', 'C#m']);
    });
    test('A, B, A conserva las dos apariciones de A', () {
      final p = armarPartesMedley(ChordProParser.parse(verso('A') + verso('B') + verso('A')));
      expect(p.map((s) => s.titulo), ['A', 'B', 'A']);
      expect(p.last.numero, 3);
    });
    test('Intro cero solo cuando hay contenido antes de la primera parte', () {
      final p = armarPartesMedley(ChordProParser.parse('{sov}\n[G]\n{eov}\n${verso('A')}'));
      expect(p.first.titulo, 'Intro del medley');
      expect(p.map((s) => s.numero), [0, 1]);
      expect(
          armarPartesMedley(ChordProParser.parse('{sov}\n{eov}\n${verso('A')}')).single.numero, 1);
    });
  });
  test('Medley antiguo: los versos y repeticiones empiezan de nuevo', () {
    final tema = ChordProParser.parse('''{sov: Verso 7}
---Grita, Canta, Danza---
{eov}
{sov: Intro}
[C] ([G] [Am]) | 2X
{eov}
{sov: Verso 8}
Texto
{eov}
{soc}
Voz
{eoc}
{sov: Verso 9}
---Yo tengo gozo, tengo alegría---
{eov}
{sov: Verso 10}
Texto
{eov}
{soc}
Voz
{eoc}''');
    final bloques = armarBloques(tema).cast<BloqueSeccion>();
    expect(bloques.first.soloAcordes, isTrue);
    expect(bloques.map((b) => b.seccion.etiqueta), ['Intro', 'Verso 1', 'Coro', 'Verso 1', 'Coro']);
    expect(tema.partes, ['Grita, Canta, Danza', 'Yo tengo gozo, tengo alegría']);
  });
  group('ordenarPorRecientes', () {
    test('ordena de la más nueva a la más antigua por creadaEn', () {
      final vieja = _cancion('vieja', creadaEn: DateTime(2026, 1, 1));
      final media = _cancion('media', creadaEn: DateTime(2026, 6, 1));
      final nueva = _cancion('nueva', creadaEn: DateTime(2026, 11, 1));

      final resultado = ordenarPorRecientes([vieja, nueva, media]);

      expect(resultado, [nueva, media, vieja]);
    });

    test('las sin creadaEn van al final, nunca antes que una con fecha', () {
      final sinFecha = _cancion('sinFecha');
      final conFecha = _cancion('conFecha', creadaEn: DateTime(2020, 1, 1));

      final resultado = ordenarPorRecientes([sinFecha, conFecha]);

      expect(resultado, [conFecha, sinFecha]);
    });

    test('si nadie tiene fecha, conserva el orden original (estable)', () {
      final a = _cancion('a');
      final b = _cancion('b');
      final c = _cancion('c');

      final resultado = ordenarPorRecientes([a, b, c]);

      expect(resultado, [a, b, c]);
    });
  });

  group('armarBloques', () {
    test('una sección sin letra y sin acordes en ninguna línea no se renderiza', () {
      const fuente = '''
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
{start_of_verse: Verso 4}
{end_of_verse}
''';
      final bloques = armarBloques(ChordProParser.parse(fuente));

      expect(bloques, hasLength(2));
      expect(bloques[0], isA<BloqueSeccion>());
      expect(bloques[1], isA<BloqueSeccionVacia>());
      final vacia = bloques[1] as BloqueSeccionVacia;
      expect(vacia.seccion.etiqueta, 'Verso 4');
    });

    test('repetición consecutiva de la misma sección se cuenta ("×2")', () {
      const fuente = '''
{start_of_chorus}
[G]Cuán grande es mi Dios
{end_of_chorus}
{start_of_chorus}
[G]Cuán grande es mi Dios
{end_of_chorus}
''';
      final bloques = armarBloques(ChordProParser.parse(fuente));

      expect(bloques, hasLength(2));
      expect(bloques[0], isA<BloqueSeccion>());
      expect(bloques[1], isA<BloqueRepeticion>());
      final repeticion = bloques[1] as BloqueRepeticion;
      expect(repeticion.consecutivas, 2);
    });

    test('repetición no consecutiva (más adelante) no lleva conteo de consecutivas', () {
      const fuente = '''
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
{start_of_chorus}
[D]Cuán grande es mi Dios
{end_of_chorus}
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
''';
      final bloques = armarBloques(ChordProParser.parse(fuente));

      expect(bloques, hasLength(3));
      expect(bloques[0], isA<BloqueSeccion>());
      expect(bloques[1], isA<BloqueSeccion>());
      expect(bloques[2], isA<BloqueRepeticion>());
      final repeticion = bloques[2] as BloqueRepeticion;
      expect(repeticion.consecutivas, isNull);
      expect(repeticion.seccion.etiqueta, 'Verso 1');
    });

    test('misma etiqueta con contenido distinto no es repetición', () {
      const fuente = '''
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
{start_of_verse: Verso 1}
[D]Otra letra distinta
{end_of_verse}
''';
      final bloques = armarBloques(ChordProParser.parse(fuente));

      expect(bloques, hasLength(2));
      expect(bloques[0], isA<BloqueSeccion>());
      expect(bloques[1], isA<BloqueSeccion>());
    });

    test('sección de solo acordes (típico de una Intro) se detecta', () {
      const fuente = '''
{start_of_verse: Intro}
[G] [D] [Em] [C]
{end_of_verse}
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
''';
      final bloques = armarBloques(ChordProParser.parse(fuente));

      expect(bloques, hasLength(2));
      final intro = bloques[0] as BloqueSeccion;
      expect(intro.soloAcordes, isTrue);
      final verso = bloques[1] as BloqueSeccion;
      expect(verso.soloAcordes, isFalse);
    });
  });
}
