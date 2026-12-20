import 'package:flutter/material.dart';
import '../../models/chordpro/chordpro_modelo.dart';
import '../../services/chordpro/chordpro_parser.dart';
import '../../services/chordpro/acorde.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/core/formato_fecha.dart';

/// "Domingo 10 de noviembre" — para tarjetas y encabezados de Actividad.
String formatearFechaActividad(DateTime fecha) => formatearFechaLarga(fecha);

/// Nota resultante de aplicar `semitonos` de offset a `tonoOriginal` —
/// misma matemática que el selector de tonalidad en vivo de
/// `DetalleAlabanzaScreen`, acá para el tono asignado a una entrada de
/// setlist en vez de un transporte temporal en pantalla.
String transponerTono(String tonoOriginal, int semitonos) =>
    Acorde.parse(tonoOriginal).transponer(semitonos).toString();

String cantidadAlabanzas(int cantidad) => cantidad == 1 ? '1 alabanza' : '$cantidad alabanzas';

/// Cuenta días civiles, independientemente de la hora y del horario de verano.
String etiquetaRelativa(DateTime fecha, [DateTime? hoy]) {
  DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final dias = civil(fecha).difference(civil(hoy ?? DateTime.now())).inDays;
  return switch (dias) { 0 => 'Hoy', 1 => 'Mañana', >= 2 && < 7 => 'En $dias días', _ => '' };
}

/// "en 18 h" / "en 3 días" / "ahora" — cuenta regresiva corta para la
/// pastilla de "Próximo servicio" (distinta de `etiquetaRelativa`, que
/// cuenta días civiles en vez de tiempo real hasta la hora del servicio).
String cuentaRegresiva(DateTime fecha, [DateTime? ahora]) {
  final diff = fecha.difference(ahora ?? DateTime.now());
  if (diff.inMinutes <= 0) return 'ahora';
  if (diff.inHours < 1) return 'en ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'en ${diff.inHours} h';
  return diff.inDays == 1 ? 'en 1 día' : 'en ${diff.inDays} días';
}

bool puedeEliminarActividades(Miembro miembro) => true;
List<SetlistEntry> ordenPlano(Actividad actividad) => actividad.entradasOrdenadas;
String? bloqueSugerido(Cancion cancion, List<BloqueSetlist> bloques) =>
    ([...bloques]..sort((a, b) => a.orden.compareTo(b.orden)))
        .where((b) => b.ritmoIds.contains(cancion.ritmoId))
        .firstOrNull
        ?.id;

List<Actividad> _recientes(Iterable<Actividad> anteriores) =>
    anteriores.toList()..sort((a, b) => b.fecha.compareTo(a.fecha));
int? ultimoTonoDe(
    {required String cancionId,
    required String cantanteId,
    required Iterable<Actividad> anteriores}) {
  for (final a in _recientes(anteriores)) {
    for (final e in ordenPlano(a).reversed) {
      if (e.cancionId == cancionId && e.cantanteId == cantanteId) return e.tonoAsignado;
    }
  }
  return null;
}

int? diasDesdeUltimoUso(String cancionId, Iterable<Actividad> anteriores, {DateTime? hoy}) {
  final fecha = _recientes(anteriores)
      .where((a) => a.setlist.any((e) => e.cancionId == cancionId))
      .firstOrNull
      ?.fecha;
  DateTime dia(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  return fecha == null ? null : dia(hoy ?? DateTime.now()).difference(dia(fecha)).inDays;
}

List<BloqueSetlist> bloquesIniciales(List<Ritmo> ritmos) {
  const nombres = ['Adoración', 'Cumbias', 'Medley', 'Coritos'];
  return [
    for (final (i, nombre) in nombres.indexed)
      BloqueSetlist(id: BloqueSetlist.nuevoId(), nombre: nombre, orden: i, ritmoIds: [
        for (final r in ritmos)
          if (r.nombre.trim().toLowerCase() == nombre.toLowerCase()) r.id
      ])
  ];
}

List<TimeOfDay> horasFrecuentes(List<Actividad> actividades) {
  final conteo = <int, int>{};
  for (final a in actividades) {
    final n = a.fecha.hour * 60 + a.fecha.minute;
    conteo[n] = (conteo[n] ?? 0) + 1;
  }
  final claves = conteo.keys.toList()
    ..sort((a, b) {
      final dif = conteo[b]!.compareTo(conteo[a]!);
      return dif == 0 ? a.compareTo(b) : dif;
    });
  final elegidas = claves.take(5).toSet();
  if (elegidas.length < 3) {
    for (final n in [540, 600, 1140, 1170]) {
      if (elegidas.length < 5) elegidas.add(n);
    }
  }
  return [for (final n in elegidas.toList()..sort()) TimeOfDay(hour: n ~/ 60, minute: n % 60)];
}

int minutosEstimados(Actividad a, Map<String, CancionChordPro> contenidos) =>
    ordenPlano(a).fold(0, (total, e) {
      final c = contenidos[e.cancionId];
      return total + (c != null && c.esMedley ? 3 * c.partes.length : 4);
    });
String tonoParte(CancionChordPro contenido, String parte, Cancion c, int offset) => transponerTono(
    contenido.secciones.firstWhere((s) => s.parte == parte).tonoBase ?? c.tonoOriginal, offset);
String textoParaCompartir(
    Actividad a, Map<String, Cancion> canciones, Map<String, String> nombres) {
  final lineas = ['🎵 ${a.nombre}', '${formatearFechaLarga(a.fecha)} · ${formatearHora(a.fecha)}'];
  final entradas = ordenPlano(a);
  var numero = 0;
  for (final b in a.bloquesOrdenados) {
    final grupo = entradas.where((e) => e.bloqueId == b.id);
    if (grupo.isEmpty) continue;
    lineas.add('');
    lineas.add(
        '${b.nombre.toUpperCase()}${grupo.any((e) => e.enganchadaConSiguiente) ? " (enganchadas)" : ""}');
    for (final e in grupo) {
      final c = canciones[e.cancionId];
      final nombre = nombres[e.cantanteId];
      final tono = c == null ? '—' : transponerTono(c.tonoOriginal, e.tonoAsignado);
      lineas.add(
          '${++numero}. ${c?.titulo ?? "Alabanza no disponible"} — $tono${nombre == null ? "" : " (canta $nombre)"}');
      if (c == null) continue;
      final contenido = ChordProParser.parse(c.contenidoChordPro);
      if (contenido.esMedley) {
        lineas.add(
            '   · ${contenido.partes.map((p) => '$p (${tonoParte(contenido, p, c, e.tonoAsignado)})').join(' · ')}');
      }
    }
  }
  return lineas.join('\n');
}
