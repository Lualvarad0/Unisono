import '../../models/actividad.dart';
import '../../models/cancion.dart';
import '../../models/chordpro/chordpro_modelo.dart';
import '../../models/estado_en_vivo_local.dart';
import '../../screens/actividades/actividad_utils.dart';
import '../../screens/contenido/cancion_utils.dart';
import '../chordpro/acorde.dart';

/// Posición en el servicio y referencia estable a la sección original para clientes v1.
class PasoEnVivo {
  const PasoEnVivo(
      {required this.entradaIndice,
      required this.bloqueId,
      required this.cancionId,
      required this.parteIndice,
      required this.seccionIndice,
      required this.vuelta,
      required this.vueltasTotales,
      required this.enganchadoConSiguiente,
      required this.seccion,
      required this.tono,
      required this.tituloCancion});
  final int entradaIndice, seccionIndice, vuelta, vueltasTotales;
  final int? parteIndice;
  final String bloqueId, cancionId, tono, tituloCancion;
  final bool enganchadoConSiguiente;
  final SeccionChordPro seccion;
  String get titulo => seccion.parte ?? tituloCancion;
  String get etiqueta =>
      seccion.etiqueta.isEmpty ? 'Sección ${seccionIndice + 1}' : seccion.etiqueta;
  String get etiquetaVuelta =>
      vueltasTotales > 1 ? '$etiqueta · $vuelta/$vueltasTotales' : etiqueta;
  bool mismaParte(PasoEnVivo otro) =>
      entradaIndice == otro.entradaIndice && parteIndice == otro.parteIndice;
}

class CambioProximo {
  const CambioProximo(this.titulo, this.primeraSeccion, this.tono, this.sinPausa);
  final String titulo, primeraSeccion;
  final String? tono;
  final bool sinPausa;
  bool get cambiaTono => tono != null;
}

/// La clave del mapa es el id de canción. Se transporta por entrada, ya que
/// una misma canción puede repetirse con otro cantante y otro tono.
List<PasoEnVivo> recorridoDe(Actividad actividad, Map<String, CancionChordPro> canciones,
    {Map<String, Cancion> datos = const {}}) {
  final pasos = <PasoEnVivo>[];
  for (final (i, e) in ordenPlano(actividad).indexed) {
    final fuente = canciones[e.cancionId];
    if (fuente == null) continue;
    final cancion = fuente.transponer(e.tonoAsignado);
    final info = datos[e.cancionId];
    final base =
        info == null ? '' : Acorde.parse(info.tonoOriginal).transponer(e.tonoAsignado).toString();
    var tono = base;
    var parte = -1;
    String? nombre;
    final indices = <int>[];
    final partes = <int?>[];
    final tonos = <String>[];
    for (final (j, s) in cancion.secciones.indexed) {
      if (s.parte != nombre) {
        nombre = s.parte;
        tono = base;
        if (nombre != null) parte++;
      }
      tono = s.tonoBase ?? tono;
      if (s.lineas.every(
          (l) => l.soloLetra.trim().isEmpty && l.segmentos.every((seg) => seg.acorde == null))) {
        continue;
      }
      indices.add(j);
      partes.add(nombre == null ? null : parte);
      tonos.add(tono);
    }
    var cursor = 0;
    for (final bloque in armarBloques(cancion)) {
      if (bloque is BloqueSeccionVacia ||
          (bloque is BloqueRepeticion && bloque.consecutivas != null)) {
        continue;
      }
      final s = switch (bloque) {
        BloqueSeccion(:final seccion) => seccion,
        BloqueRepeticion(:final seccion) => seccion,
        _ => throw StateError('Sección vacía')
      };
      // armarBloques comprime las copias contiguas. Los índices originales
      // permiten reconstruir cada vuelta incluso al volver a un coro anterior.
      if (cursor >= indices.length) break;
      final original = cancion.secciones[indices[cursor]];
      var fin = cursor + 1;
      while (fin < indices.length &&
          partes[fin] == partes[cursor] &&
          cancion.secciones[indices[fin]] == original) {
        fin++;
      }
      final inicio = cursor;
      for (; cursor < fin; cursor++) {
        pasos.add(PasoEnVivo(
            entradaIndice: i,
            bloqueId: e.bloqueId!,
            cancionId: e.cancionId,
            parteIndice: partes[cursor],
            seccionIndice: indices[cursor],
            vuelta: cursor - inicio + 1,
            vueltasTotales: fin - inicio,
            enganchadoConSiguiente: cursor == indices.length - 1 && e.enganchadaConSiguiente,
            seccion: s,
            tono: tonos[cursor],
            tituloCancion: info?.titulo ?? e.cancionId));
      }
    }
  }
  return List.unmodifiable(pasos);
}

PasoEnVivo? siguiente(List<PasoEnVivo> recorrido, int i) =>
    i >= 0 && i + 1 < recorrido.length ? recorrido[i + 1] : null;
CambioProximo? cambioAlTerminar(List<PasoEnVivo> recorrido, int i) {
  final otro = siguiente(recorrido, i);
  if (otro == null || otro.mismaParte(recorrido[i])) return null;
  return CambioProximo(otro.titulo, otro.etiqueta,
      otro.tono == recorrido[i].tono ? null : otro.tono, recorrido[i].enganchadoConSiguiente);
}

String rutaDe(PasoEnVivo p) => [
      p.tituloCancion,
      if (p.parteIndice != null) '${p.parteIndice! + 1} · ${p.titulo}',
      p.etiqueta
    ].join(' › ');

/// Para mensajes v1 se busca la sección original, incluso si había vacías.
int indiceRecibido(List<PasoEnVivo> pasos, EstadoEnVivoLocal estado) {
  if (estado.versionContrato > 2) return -1;
  if (estado.versionContrato == 2 && estado.pasoActivoIndice != null) {
    final i = estado.pasoActivoIndice!;
    return i >= 0 &&
            i < pasos.length &&
            (estado.cancionActivaId == null || pasos[i].cancionId == estado.cancionActivaId)
        ? i
        : -1;
  }
  return pasos.indexWhere((p) =>
      p.cancionId == estado.cancionActivaId && p.seccionIndice == estado.seccionActivaIndice);
}
