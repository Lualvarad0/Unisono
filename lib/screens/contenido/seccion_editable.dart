part of 'editor_simple_screen.dart';

class _SeccionEditable {
  _SeccionEditable({required this.tipo, this.parte})
      : lineas = [LineaEditable()];
  _SeccionEditable.desde(SeccionChordPro s)
      : tipo = s.tipo,
        parte = s.parte,
        nombre = s.etiqueta,
        lineas = s.lineas.map(LineaEditable.desde).toList() {
    tonoController.text = s.tonoBase ?? '';
  }
  factory _SeccionEditable.duplicadaDe(_SeccionEditable s) {
    final copia = _SeccionEditable.desde(SeccionChordPro(
        tipo: s.tipo,
        parte: s.parte,
        tonoBase: s.tonoController.text,
        etiqueta: s.nombre ?? '',
        lineas: s.lineas.map((l) => l.construir()).toList()));
    copia.nombre = s.nombre;
    return copia;
  }
  TipoSeccion tipo;
  String? parte, nombre;
  final List<LineaEditable> lineas;
  final tonoController = TextEditingController();
  String get texto =>
      lineas.where((l) => !l.soloAcordes).map((l) => l.letra).join('\n');
  bool get instrumental =>
      lineas.isNotEmpty && lineas.every((l) => l.soloAcordes);
  bool get vacia =>
      lineas.every((l) => l.construir().toChordPro().trim().isEmpty);
  void dispose() => tonoController.dispose();

  // El campo muestra solo los renglones cantados. Mapea los anclajes
  // alrededor del rango reemplazado, incluso si se insertaron saltos de línea.
  void escribir(String nuevo) {
    final antes = texto;
    if (antes == nuevo) return;
    var inicio = 0, fin = antes.length, tope = nuevo.length;
    while (inicio < fin && inicio < tope && antes[inicio] == nuevo[inicio]) {
      inicio++;
    }
    while (fin > inicio && tope > inicio && antes[fin - 1] == nuevo[tope - 1]) {
      fin--;
      tope--;
    }
    final filas = nuevo.split('\n').map((s) => LineaEditable(s)).toList();
    final instrumentos = <int, List<LineaEditable>>{};
    int mover(int p) => p < inicio
        ? p
        : p >= fin
            ? p + tope - fin
            : inicio;
    (int, int) ubicar(int p) {
      for (final (i, l) in filas.indexed) {
        if (p <= l.letra.length) return (i, p);
        p -= l.letra.length + 1;
      }
      return (filas.length, 0);
    }

    var base = 0;
    for (final l in lineas) {
      if (l.soloAcordes) {
        final i = base > antes.length ? filas.length : ubicar(mover(base)).$1;
        (instrumentos[i] ??= []).add(l);
        continue;
      }
      for (final a in l.acordes) {
        final pos = base + a.indice;
        if (pos >= inicio && pos < fin && inicio == tope) continue;
        final (i, j) = ubicar(mover(pos));
        filas[i].colocar(a, j);
      }
      base += l.letra.length + 1;
    }
    lineas
      ..clear()
      ..addAll([
        for (var i = 0; i <= filas.length; i++) ...[
          ...?instrumentos[i],
          if (i < filas.length) filas[i]
        ]
      ]);
  }
}
