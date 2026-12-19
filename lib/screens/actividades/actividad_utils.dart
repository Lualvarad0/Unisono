import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/core/formato_fecha.dart';

const escalaCromatica = [
  'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B', //
];

/// "Domingo 10 de noviembre" — para tarjetas y encabezados de Actividad.
/// No usa `intl` a propósito: mantiene el arranque de la app sin un paso
/// async extra de inicialización de locale (ver `AppAlabanzas` en
/// `app.dart`, que ya maneja su propio estado de arranque).
String formatearFechaActividad(DateTime fecha) {
  final dia = diasSemana[fecha.weekday - 1];
  final mes = meses[fecha.month - 1];
  return '${dia[0].toUpperCase()}${dia.substring(1)} ${fecha.day} de $mes';
}

/// Nota resultante de aplicar `semitonos` de offset a `tonoOriginal` —
/// misma matemática que el selector de tonalidad en vivo de
/// `DetalleAlabanzaScreen`, acá para el tono asignado a una entrada de
/// setlist en vez de un transporte temporal en pantalla.
String transponerTono(String tonoOriginal, int semitonos) {
  final origen = escalaCromatica.indexOf(tonoOriginal);
  if (origen == -1) return tonoOriginal;
  final destino = ((origen + semitonos) % 12 + 12) % 12;
  return escalaCromatica[destino];
}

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
