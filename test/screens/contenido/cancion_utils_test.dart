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
