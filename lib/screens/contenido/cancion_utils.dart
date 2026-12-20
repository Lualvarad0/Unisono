import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/chordpro/chordpro_modelo.dart';

/// Un bloque a dibujar en el cuerpo de la Vista de canción (rediseño Paso
/// 5), ya resuelta la deduplicación de secciones vacías y repetidas — ver
/// [armarBloques]. `sealed` para que el widget que arma la pantalla tenga
/// que cubrir los tres casos con un `switch`.
sealed class BloqueVista {
  const BloqueVista();
}

/// Sección con contenido propio: se dibuja tal cual. [soloAcordes] es
/// true cuando ninguna de sus líneas tiene letra pero sí al menos un
/// acorde (típico de una Intro/interludio) — ahí la pantalla muestra los
/// acordes como fichas en vez de `LineaChordProWidget`.
class BloqueSeccion extends BloqueVista {
  const BloqueSeccion(this.seccion, {required this.soloAcordes});

  final SeccionChordPro seccion;
  final bool soloAcordes;
}

/// Sección sin letra ni acordes en ninguna línea. No se dibuja ni tiene
/// chip en el mapa de partes — salvo que el equipo le haya dejado notas,
/// algo que llega por stream y por eso se decide en el widget, no acá.
class BloqueSeccionVacia extends BloqueVista {
  const BloqueSeccionVacia(this.seccion);

  final SeccionChordPro seccion;
}

/// Repetición de una sección ya mostrada antes (mismo `tipo` + `etiqueta`
/// + `lineas`): en vez de repetir el contenido, una fila compacta con un
/// ícono de repetir. [consecutivas] es el total de copias seguidas de la
/// original que esta fila compacta (≥ 2) cuando la repetición es
/// inmediata; `null` cuando la repetición aparece más adelante, lejos de
/// la original ("se muestra donde cae", sin contar cuántas van).
class BloqueRepeticion extends BloqueVista {
  const BloqueRepeticion(this.seccion, {this.consecutivas});

  final SeccionChordPro seccion;
  final int? consecutivas;
}

/// Arma, en orden, los bloques a dibujar en el cuerpo de la Vista de
/// canción a partir de las secciones ya parseadas (y, si corresponde, ya
/// transportadas): oculta las vacías, y reemplaza por una fila compacta
/// cualquier sección que repita exactamente una ya mostrada antes (mismo
/// tipo, etiqueta y líneas — comparación por `==` de `Equatable`). Una
/// misma etiqueta con contenido distinto no cuenta como repetición.
List<BloqueVista> armarBloques(CancionChordPro cancion) {
  final bloques = <BloqueVista>[];
  final mostradas = <SeccionChordPro>[];
  SeccionChordPro? anterior;

  String? parte;
  var verso = 0;
  final etiquetas = <SeccionChordPro, SeccionChordPro>{};
  for (final original in cancion.secciones) {
    if (original.parte != parte) {
      parte = original.parte;
      anterior = null;
      mostradas.clear();
      etiquetas.clear();
      verso = 0;
    }
    var seccion = original;
    if (parte != null &&
        !_esVacia(original) &&
        (RegExp(r'^Verso(?:\s+\d+)?$', caseSensitive: false).hasMatch(original.etiqueta) ||
            original.etiqueta.isEmpty)) {
      seccion = etiquetas.putIfAbsent(
          original,
          () => SeccionChordPro(
              tipo: original.tipo,
              etiqueta: 'Verso ${++verso}',
              parte: parte,
              tonoBase: original.tonoBase,
              lineas: original.lineas));
    }
    if (_esVacia(seccion)) {
      bloques.add(BloqueSeccionVacia(seccion));
      continue;
    }

    if (seccion == anterior) {
      final ultimo = bloques.last;
      if (ultimo is BloqueRepeticion && ultimo.consecutivas != null) {
        bloques[bloques.length - 1] =
            BloqueRepeticion(seccion, consecutivas: ultimo.consecutivas! + 1);
      } else {
        bloques.add(BloqueRepeticion(seccion, consecutivas: 2));
      }
    } else if (mostradas.contains(seccion)) {
      bloques.add(BloqueRepeticion(seccion));
    } else {
      bloques.add(BloqueSeccion(seccion, soloAcordes: _esSoloAcordes(seccion)));
      mostradas.add(seccion);
    }
    anterior = seccion;
  }
  return bloques;
}

bool _esVacia(SeccionChordPro seccion) {
  return seccion.lineas.every((l) => l.soloLetra.trim().isEmpty) &&
      seccion.lineas.every((l) => l.segmentos.every((s) => s.acorde == null));
}

bool _esSoloAcordes(SeccionChordPro seccion) {
  if (seccion.lineas.isEmpty) return false;
  final todasSinLetra = seccion.lineas.every((l) => l.esProgresion || l.soloLetra.trim().isEmpty);
  final tieneAcorde = seccion.lineas.any((l) => l.segmentos.any((s) => s.acorde != null));
  return todasSinLetra && tieneAcorde;
}

/// Ordena por `creadaEn` descendente (más nueva primero) — para la
/// sección RECIENTES de Home. Las que no tienen `creadaEn` (contenido
/// viejo, de antes de que `Cancion` guardara esa fecha) van al final,
/// nunca antes que una con fecha. Usa el índice original como segundo
/// criterio en vez de confiar en que `List.sort` sea estable, para que
/// el orden entre empates (incluido "nadie tiene fecha") no cambie de
/// una pasada a otra.
List<Cancion> ordenarPorRecientes(List<Cancion> canciones) {
  final indexadas = canciones.indexed.toList()
    ..sort((a, b) {
      final fechaA = a.$2.creadaEn;
      final fechaB = b.$2.creadaEn;
      if (fechaA == null && fechaB == null) return a.$1.compareTo(b.$1);
      if (fechaA == null) return 1;
      if (fechaB == null) return -1;
      final comparacion = fechaB.compareTo(fechaA);
      return comparacion != 0 ? comparacion : a.$1.compareTo(b.$1);
    });
  return [for (final (_, cancion) in indexadas) cancion];
}

/// Datos de navegación de una sección dentro de su canción.
class ChipSeccionVista {
  const ChipSeccionVista(this.etiqueta, this.conteo, this.indiceBloque);
  final String etiqueta;
  final int conteo;
  final int indiceBloque;
}

/// Un tramo continuo del medley. El número cero identifica la introducción.
class ParteMedleyVista {
  const ParteMedleyVista(this.numero, this.titulo, this.tono, this.bloques, this.chips);
  final int numero;
  final String titulo;
  final String tono;
  final List<BloqueVista> bloques;
  final List<ChipSeccionVista> chips;
}

SeccionChordPro seccionDeBloque(BloqueVista bloque) => switch (bloque) {
      BloqueSeccion(:final seccion) => seccion,
      BloqueSeccionVacia(:final seccion) => seccion,
      BloqueRepeticion(:final seccion) => seccion,
    };

/// El tono general pertenece a Cancion, fuera del documento ChordPro.
/// Las partes se agrupan por continuidad para distinguir A, B, A.
List<ParteMedleyVista> armarPartesMedley(CancionChordPro cancionTranspuesta,
    {String tonoActual = '', bool soloLetra = false, Set<String> conNota = const {}}) {
  final partes = <ParteMedleyVista>[];
  final todos = armarBloques(cancionTranspuesta);
  var numero = 0;
  for (var i = 0; i < todos.length;) {
    final primera = seccionDeBloque(todos[i]);
    final titulo = primera.parte;
    final bloques = <BloqueVista>[];
    final indices = <SeccionChordPro, int>{};
    final chips = <ChipSeccionVista>[];
    while (i < todos.length && seccionDeBloque(todos[i]).parte == titulo) {
      final b = todos[i++];
      final s = seccionDeBloque(b);
      if (b is BloqueSeccionVacia && !conNota.contains(s.etiqueta)) continue;
      if (b is BloqueSeccion && b.soloAcordes && soloLetra) continue;
      if (b is BloqueRepeticion) {
        final destino = indices[s];
        if (destino == null) continue;
        final chip = chips[destino];
        chips[destino] = ChipSeccionVista(
            chip.etiqueta, chip.conteo + (b.consecutivas ?? 2) - 1, chip.indiceBloque);
      } else {
        indices[s] = chips.length;
        chips.add(ChipSeccionVista(s.etiqueta, 1, bloques.length));
      }
      bloques.add(b);
    }
    if (titulo == null && bloques.isEmpty) continue;
    final intro = titulo == null && partes.isEmpty;
    partes.add(ParteMedleyVista(
        intro ? 0 : ++numero,
        titulo ?? (intro ? 'Intro del medley' : 'Interludio'),
        primera.tonoBase ?? tonoActual,
        bloques,
        chips));
  }
  return partes;
}
