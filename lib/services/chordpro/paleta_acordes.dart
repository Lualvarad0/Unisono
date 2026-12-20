import 'acorde.dart';

const tonos = ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B'];

int indiceTono(String tono) {
  final nota = Acorde.parse(tono).nota;
  final i = tonos.indexOf(nota);
  return i >= 0
      ? i
      : const {
            'Db': 1,
            'D#': 3,
            'Gb': 6,
            'G#': 8,
            'A#': 10,
            'Cb': 11,
            'B#': 0,
            'E#': 5,
            'Fb': 4
          }[nota] ??
          0;
}

String _grado(String tono, int n) {
  final raiz = Acorde.parse(tono);
  final bemoles = (n == 10 && raiz.nota == 'C') ||
      raiz.nota.contains('b') ||
      (tono.endsWith('m')
          ? ['D', 'G', 'C', 'F'].contains(raiz.nota)
          : raiz.nota == 'F');
  final base = Acorde.parse(bemoles ? 'Bb' : 'C');
  return base.transponer(indiceTono(tono) + n - indiceTono(base.nota)).nota;
}

List<String> acordesDiatonicos(String tono) {
  String g(int n) => _grado(tono, n);
  return tono.endsWith('m')
      ? ['${g(0)}m', g(3), '${g(5)}m', '${g(7)}m', g(7), g(8), g(10)]
      : [g(0), '${g(2)}m', '${g(4)}m', g(5), g(7), '${g(9)}m'];
}

List<String> acordesCercanos(String tono) {
  String g(int n) => _grado(tono, n);
  if (tono.endsWith('m')) {
    return ['${g(7)}7', '${g(2)}7', g(10), g(5), '${g(0)}m7'];
  }
  return [g(2), g(4), '${g(7)}7', '${g(5)}/${g(9)}', g(10)];
}

List<String> paletaPara({required String tono, required List<String> usados}) {
  final cuenta = <String, int>{};
  for (final a in usados) {
    cuenta[a] = (cuenta[a] ?? 0) + 1;
  }
  final orden = cuenta.keys.toList();
  final frecuentes = [...orden]..sort((a, b) {
      final diferencia = cuenta[b]!.compareTo(cuenta[a]!);
      return diferencia != 0
          ? diferencia
          : orden.indexOf(a).compareTo(orden.indexOf(b));
    });
  return {...frecuentes, ...acordesDiatonicos(tono), ...acordesCercanos(tono)}
      .toList();
}

/// Solo transporta acordes y modulaciones. Conserva el resto del archivo original.
String cambiarTono(String contenido, String origen, String destino,
    {required bool transponer}) {
  if (!transponer) return contenido;
  final n = indiceTono(destino) - indiceTono(origen);
  return contenido.replaceAllMapped(
      RegExp(r'(\[)([^\]\n]+)\]|(\{\s*(?:key|k)\s*:\s*)([^}\n]+)\}',
          caseSensitive: false), (m) {
    final a = Acorde.parse(m[2] ?? m[4]!);
    if (!a.reconocido) return m[0]!;
    final nuevo = a.transponer(n);
    return m[1] != null ? '[$nuevo]' : '${m[3]}$nuevo}';
  });
}

const menores = [
  'Cm',
  'C#m',
  'Dm',
  'Ebm',
  'Em',
  'Fm',
  'F#m',
  'Gm',
  'G#m',
  'Am',
  'Bbm',
  'Bm'
];
String relativo(String t) => t.endsWith('m')
    ? tonos[(indiceTono(t) + 3) % 12]
    : menores[(indiceTono(t) + 9) % 12];
String nombreTono(String t) {
  final nota = Acorde.parse(t).nota;
  if (nota.isEmpty) return t;
  const nombres = {
    'A': 'La',
    'B': 'Si',
    'C': 'Do',
    'D': 'Re',
    'E': 'Mi',
    'F': 'Fa',
    'G': 'Sol'
  };
  return '${nombres[nota[0]]}${nota.substring(1)} ${t.endsWith("m") ? "menor" : "mayor"}';
}

String? detectarTono(Iterable<String> usados) {
  String clave(Acorde a) =>
      '${indiceTono(a.nota)}${a.sufijo.startsWith("m") && !a.sufijo.startsWith("maj") ? "m" : ""}';
  final notas =
      usados.map(Acorde.parse).where((a) => a.reconocido).map(clave).toList();
  if (notas.length < 3) return null;
  var mejor = 0;
  String? tono;
  for (final t in [...tonos, ...menores]) {
    final escala = acordesDiatonicos(t).map(Acorde.parse).map(clave).toSet();
    final n = notas.where(escala.contains).length;
    if (n < notas.length * .75) continue;
    final raiz = clave(Acorde.parse(t));
    final peso =
        n * 4 + (notas.first == raiz ? 2 : 0) + (notas.last == raiz ? 1 : 0);
    if (peso > mejor) {
      mejor = peso;
      tono = t;
    }
  }
  return tono;
}

String? sugerirTono(List<String> usados, String actual) {
  final t = detectarTono(usados);
  return t == actual ? null : t;
}
