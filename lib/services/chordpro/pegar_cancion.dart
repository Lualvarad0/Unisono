import '../../models/chordpro/chordpro_modelo.dart';
import 'chordpro_parser.dart';
import 'editor_simple.dart';

final _titulo = RegExp(
    r'^\[?(coro(?: final)?|estribillo|verso|estrofa|intro(?:ducci[oó]n)?|puente|pre[- ]?coro|interludio|final|tag|instrumental|solo|outro)\s*(\d*)\]?:?$',
    caseSensitive: false);
final _nota = RegExp(
    r'^(?:[A-G]|Do|Re|Mi|Fa|Sol|La|Si)[#b]?(?:maj|min|m|M|sus|dim|aug|add|[0-9+#b-])*(?:/(?:[A-G]|Do|Re|Mi|Fa|Sol|La|Si)[#b]?)?$');
final _marca = RegExp(r'^(?:[()|:]|x\d+|\d+x)$', caseSensitive: false);

String? _instrumental(String texto) {
  final tokens = texto
      .replaceAllMapped(RegExp(r'[|():]'), (m) => ' ${m[0]} ')
      .trim()
      .split(RegExp(r'\s+'));
  if (!tokens.any(_nota.hasMatch) ||
      tokens.any((t) => !_marca.hasMatch(t) && !_nota.hasMatch(t))) {
    return null;
  }
  return tokens.map((t) => _nota.hasMatch(t) ? '[$t]' : t).join(' ');
}

CancionChordPro pegarCancion(String texto) {
  final entradas = texto.replaceAll('\r', '').split('\n');
  final salida = <String>[];
  var numero = 0;
  String? bloque;
  bool explicito = false;
  void cerrar() {
    if (bloque != null) salida.add('{end_of_$bloque}');
    bloque = null;
  }

  void abrir(String nombre, String tipo) {
    cerrar();
    bloque = tipo;
    salida.add('{start_of_$tipo: $nombre}');
  }

  for (var i = 0; i < entradas.length; i++) {
    final original = entradas[i].trimRight();
    final linea = original.trim();
    if (linea.startsWith('{') || linea.startsWith('#')) {
      if (RegExp(r'^\{(?:start_of_|so|part|medley)').hasMatch(linea)) {
        cerrar();
        explicito = true;
      }
      if (RegExp(r'^\{(?:end_of_|eo)').hasMatch(linea)) explicito = false;
      salida.add(original);
      continue;
    }
    if (linea.isEmpty) {
      if (explicito) {
        salida.add('');
      } else {
        cerrar();
      }
      continue;
    }
    final titulo = _titulo.firstMatch(linea);
    if (titulo != null && !explicito) {
      var nombre = titulo[1]!
          .toLowerCase()
          .replaceFirst(RegExp('pre[- ]?coro'), 'pre-coro');
      nombre = switch (nombre) {
        'estrofa' => 'verso',
        'estribillo' => 'coro',
        'introduccion' || 'introducción' => 'intro',
        _ => nombre
      };
      final tipo = switch (nombre) {
        'coro' || 'coro final' => 'chorus',
        'puente' => 'bridge',
        'pre-coro' => 'prechorus',
        'tag' => 'tag',
        _ => 'verse'
      };
      abrir(
          '${nombre[0].toUpperCase()}${nombre.substring(1)} ${titulo[2]}'
              .trim(),
          tipo);
      continue;
    }
    if (!explicito && bloque == null) abrir('Verso ${++numero}', 'verse');
    final compases = _instrumental(linea);
    final siguiente =
        i + 1 < entradas.length ? entradas[i + 1].trimRight() : '';
    if (compases != null &&
        linea.split(RegExp(r'\s+')).every(_nota.hasMatch) &&
        siguiente.trim().isNotEmpty &&
        !_titulo.hasMatch(siguiente.trim()) &&
        !RegExp(r'[\[\]{}#]').hasMatch(siguiente) &&
        _instrumental(siguiente) == null) {
      salida
          .add(EditorSimpleConversor.aLinea(original, siguiente).toChordPro());
      i++;
    } else {
      salida.add(compases ?? original);
    }
  }
  cerrar();
  return ChordProParser.parse(salida.join('\n'));
}
