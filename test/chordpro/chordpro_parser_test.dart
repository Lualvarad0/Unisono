import 'package:app_alabanzas/services/chordpro/linea_editable.dart';
import 'package:app_alabanzas/models/chordpro/chordpro_modelo.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const _fuente = '''
{title: Cuán Grande Es Mi Dios}
{key: G}
{start_of_verse: Verso 1}
[G]Cuán grande [D]es tu amor
[Em]Grande en poder[C]
{end_of_verse}
{start_of_chorus}
[G]Cuán grande [D]es mi Dios
{end_of_chorus}
''';

CancionChordPro _abrir(String texto) {
  final fuente = FuenteEditor(texto);
  final copia = CancionChordPro(secciones: [
    for (final s in fuente.cancion.secciones)
      SeccionChordPro(
          tipo: s.tipo,
          parte: s.parte,
          tonoBase: s.tonoBase,
          etiqueta: s.etiqueta,
          lineas: [
            for (final l in s.lineas) LineaEditable.desde(l).construir()
          ])
  ]);
  expect(fuente.guardar(copia), texto);
  return ChordProParser.parse(texto);
}

void main() {
  test(
      'Intro de LaCuerda',
      () => _abrir(
          '{start_of_verse: Intro}\n| [Am] [F] | [C] | 2X\n{end_of_verse}\n\n'));
  test('Partes, alias, transporte e ida y vuelta', () {
    final tema = _abrir('''{part: Una}
{sov: Intro}
{key: C}
[C] ([G]) x2
{eov}
{soc}
[C]Voz
{eoc}
{parte: Dos}
[D]Otra
{medley: Una}
Vuelve''');
    expect(tema.esMedley, isTrue);
    expect(tema.partes, ['Una', 'Dos']);
    expect(tema.transponer(2).secciones.map((s) => s.parte),
        ['Una', 'Una', 'Dos', 'Una']);
    expect(tema.toChordPro(), contains('{part: Dos}'));
    expect(_abrir(tema.toChordPro()), tema);
    expect(_abrir('normal').esMedley, isFalse);
  });
  test(
      'Reconoce separadores antiguos sin confundir acordes ni líneas decorativas',
      () {
    final tema = _abrir(
        '---Título---\nTexto\n---[G]Cantando---\n--------\n=== Otra   parte ===\nFin');
    expect(tema.partes, ['Título', 'Otra parte']);
    expect(tema.secciones.first.lineas.length, 3);
    expect(_abrir(tema.toChordPro()), tema);
  });
  test('separa el documento en secciones con su tipo y etiqueta', () {
    final cancion = _abrir(_fuente);
    expect(cancion.secciones, hasLength(2));
    expect(cancion.secciones[0].tipo, TipoSeccion.verso);
    expect(cancion.secciones[0].etiqueta, 'Verso 1');
    expect(cancion.secciones[1].tipo, TipoSeccion.coro);
    expect(cancion.secciones[1].etiqueta, 'Coro'); // etiqueta por defecto
  });

  test('ignora directivas de metadata como title y key', () {
    final cancion = _abrir(_fuente);
    final todaLaLetra = cancion.secciones
        .expand((s) => s.lineas)
        .map((l) => l.soloLetra)
        .join(' ');
    expect(todaLaLetra, isNot(contains('Cuán Grande Es Mi Dios')));
  });

  test('parsea acordes y letra intercalados en una línea', () {
    final cancion = _abrir(_fuente);
    final primeraLinea = cancion.secciones[0].lineas[0];
    expect(primeraLinea.soloLetra, 'Cuán grande es tu amor');
    expect(primeraLinea.segmentos.first.acorde?.toString(), 'G');
  });

  test('transponer cambia los acordes pero no la letra', () {
    final original = _abrir(_fuente);
    final transportada = original.transponer(2);
    expect(
      transportada.secciones[0].lineas[0].soloLetra,
      original.secciones[0].lineas[0].soloLetra,
    );
    expect(
      transportada.secciones[0].lineas[0].segmentos.first.acorde?.toString(),
      'A',
    );
  });

  test('round-trip: parse -> toChordPro -> parse da el mismo resultado', () {
    final original = _abrir(_fuente);
    final reconstruido = _abrir(original.toChordPro());
    expect(reconstruido, original);
  });

  test('ignora líneas de comentario que empiezan con #', () {
    const conComentario = '''
# esto es un comentario, no debe aparecer
{start_of_verse}
[C]Hola
{end_of_verse}
''';
    final cancion = _abrir(conComentario);
    expect(cancion.secciones, hasLength(1));
    expect(cancion.secciones[0].lineas[0].soloLetra, 'Hola');
  });

  test('{key: ...} dentro de una sección marca su tono para popurrís', () {
    const conCambioDeTono = '''
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
{start_of_bridge: Puente cumbia}
{key: Bm}
[Bm]Otra canción del popurrí
{end_of_bridge}
''';
    final cancion = _abrir(conCambioDeTono);
    expect(cancion.secciones[0].tonoBase, isNull);
    expect(cancion.secciones[1].tonoBase, 'Bm');
  });

  test('{key: ...} fuera de una sección se ignora (es metadata suelta)', () {
    final cancion = _abrir(_fuente);
    expect(cancion.secciones[0].tonoBase, isNull);
  });

  test('transponer también transporta el tono de sección (incluye menores)',
      () {
    const conCambioDeTono = '''
{start_of_bridge: Puente cumbia}
{key: Bm}
[Bm]Otra canción del popurrí
{end_of_bridge}
''';
    final original = _abrir(conCambioDeTono);
    final transportada = original.transponer(2);
    expect(transportada.secciones[0].tonoBase, 'C#m');
  });

  test('round-trip conserva el tono de sección de un popurrí', () {
    const conCambioDeTono = '''
{start_of_verse: Verso 1}
[G]Cuán grande es tu amor
{end_of_verse}
{start_of_bridge: Puente cumbia}
{key: Bm}
[Bm]Otra canción del popurrí
{end_of_bridge}
''';
    final original = _abrir(conCambioDeTono);
    final reconstruido = _abrir(original.toChordPro());
    expect(reconstruido, original);
  });

  test('quita etiquetas HTML sueltas que se cuelan de una importación web', () {
    const conHtml = '''
{start_of_verse}
[C]<em>Bueno es Dios</em>
{end_of_verse}
''';
    final cancion = _abrir(conHtml);
    expect(cancion.secciones[0].lineas[0].soloLetra, 'Bueno es Dios');
  });

  test('conserva líneas en blanco dentro de una sección (separan estrofas)',
      () {
    const conBlanco = '''
{start_of_verse}
[C]Primera línea

[C]Segunda línea después de un espacio
{end_of_verse}
''';
    final cancion = _abrir(conBlanco);
    expect(cancion.secciones[0].lineas, hasLength(3));
    expect(cancion.secciones[0].lineas[1].soloLetra, '');
  });
}
