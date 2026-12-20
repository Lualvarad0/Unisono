import '../../models/chordpro/chordpro_modelo.dart';
import 'acorde.dart';
import 'chordpro_parser.dart';

class AcordeEnLetra {
  AcordeEnLetra(this.indice, this.acorde);
  int indice;
  String acorde;
}

class LineaEditable {
  LineaEditable([this.letra = '']);
  LineaEditable.soloAcordes()
      : letra = '',
        soloAcordes = true;
  String letra;
  bool soloAcordes = false;
  final acordes = <AcordeEnLetra>[];
  final compases = <List<String>>[];
  int repeticiones = 1;
  bool get conCifrado =>
      acordes.isEmpty && RegExp(r'\[[^\]]+\]').hasMatch(letra);
  String? _original, _normalizada;

  factory LineaEditable.desde(LineaChordPro l) {
    if (l.esProgresion) {
      final raw = l.toChordPro();
      final linea = _leer(raw);
      if (linea == null) return LineaEditable(raw);
      linea._original = raw;
      linea._normalizada = linea._progresion;
      return linea;
    }
    final linea = LineaEditable(l.soloLetra);
    var i = 0;
    for (final s in l.segmentos) {
      if (s.acorde != null) {
        linea.acordes.add(AcordeEnLetra(i, s.acorde!.toString()));
      }
      i += s.letra.length;
    }
    return linea;
  }

  static LineaEditable? _leer(String raw) {
    final linea = LineaEditable.soloAcordes();
    final rep = RegExp(r'(?:x\s*([1-4])|([1-4])\s*x)\s*$', caseSensitive: false)
        .firstMatch(raw);
    if (rep != null) {
      linea.repeticiones = int.parse(rep[1] ?? rep[2]!);
      raw = raw.substring(0, rep.start);
    }
    raw = raw.trim();
    if (raw.startsWith('(') && raw.endsWith(')')) {
      raw = raw.substring(1, raw.length - 1).trim();
    }
    final barras = raw.contains('|');
    final acorde = RegExp(r'\[([^\]]+)\]');
    for (final grupo in raw
        .replaceFirst(RegExp(r'^\|'), '')
        .replaceFirst(RegExp(r'\|$'), '')
        .split('|')) {
      final notas = acorde.allMatches(grupo).map((m) => m[1]!).toList();
      if (notas.isEmpty || grupo.replaceAll(acorde, '').trim().isNotEmpty) {
        return null;
      }
      if (barras) {
        if (notas.length > 3) return null;
        linea.compases.add(notas);
      } else {
        for (final nota in notas) {
          linea.compases.add([nota]);
        }
      }
    }
    return linea;
  }

  String get _progresion {
    if (compases.isEmpty) return '';
    final grupos =
        compases.map((c) => c.map((a) => '[$a]').join(' ')).join(' | ');
    return '| $grupos |${repeticiones > 1 ? ' x$repeticiones' : ''}';
  }

  LineaChordPro construir() {
    if (soloAcordes) {
      return ChordProParser.parseLinea(
          _progresion == _normalizada ? _original! : _progresion);
    }
    if (conCifrado) return ChordProParser.parseLinea(letra);
    final segmentos = <SegmentoChordPro>[];
    var inicio = 0;
    Acorde? anterior;
    for (final a in acordes) {
      if (inicio < a.indice || anterior != null) {
        segmentos.add(SegmentoChordPro(
            acorde: anterior, letra: letra.substring(inicio, a.indice)));
      }
      anterior = Acorde.parse(a.acorde);
      inicio = a.indice;
    }
    segmentos.add(
        SegmentoChordPro(acorde: anterior, letra: letra.substring(inicio)));
    return LineaChordPro(segmentos: segmentos);
  }

  void colocar(AcordeEnLetra a, int indice) {
    acordes.remove(a);
    a.indice = indice;
    final i = acordes.indexWhere((b) => b.indice > indice);
    acordes.insert(i < 0 ? acordes.length : i, a);
  }
}

/// El parser omite comentarios, espacios y directivas desconocidas.
/// Mientras la edición sea equivalente, conserva la fuente byte por byte.
class FuenteEditor {
  FuenteEditor(this.original);
  final String original;
  late final cancion = ChordProParser.parse(original);
  late final _inicio = cancion.toChordPro();
  String guardar(CancionChordPro actual) {
    final texto = actual.toChordPro();
    return texto == _inicio ? original : texto;
  }
}
