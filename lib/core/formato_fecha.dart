/// Nombres en español para formatear fechas a mano en toda la app — sin
/// `intl` a propósito, para no sumarle un paso async de inicialización de
/// locale al arranque (ver `AppAlabanzas` en `app.dart`).
const diasSemana = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo', //
];

const meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', //
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// "10 de noviembre de 1998" — fecha larga con año, para cumpleaños y
/// cualquier contexto donde el año importe (a diferencia de la fecha de
/// una Actividad, que es siempre cercana y no lo necesita).
String formatearFechaLarga(DateTime fecha) {
  return '${fecha.day} de ${meses[fecha.month - 1]} de ${fecha.year}';
}

/// "7:00 p. m." — hora en formato 12 h, para el encabezado de En vivo.
String formatearHora(DateTime fecha) {
  final hora12 = fecha.hour % 12 == 0 ? 12 : fecha.hour % 12;
  final minuto = fecha.minute.toString().padLeft(2, '0');
  return '$hora12:$minuto ${fecha.hour < 12 ? 'a. m.' : 'p. m.'}';
}

/// "hace 2 h" / "ayer" / "hace 3 días" — para la sección Recientes de
/// Home. Cuenta días civiles (como `etiquetaRelativa`) para "ayer" y en
/// adelante, y horas/minutos reales dentro del mismo día.
String formatearTiempoRelativo(DateTime fecha, [DateTime? ahora]) {
  final ahoraF = ahora ?? DateTime.now();
  DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final dias = civil(ahoraF).difference(civil(fecha)).inDays;
  if (dias <= 0) {
    final horas = ahoraF.difference(fecha).inHours;
    if (horas < 1) {
      final minutos = ahoraF.difference(fecha).inMinutes;
      return minutos <= 0 ? 'justo ahora' : 'hace $minutos min';
    }
    return 'hace $horas h';
  }
  return dias == 1 ? 'ayer' : 'hace $dias días';
}
