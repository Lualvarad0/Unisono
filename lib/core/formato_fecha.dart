import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Nombres compartidos por los calendarios y las tarjetas.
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
String formatearFechaConAnio(DateTime fecha) {
  return '${fecha.day} de ${meses[fecha.month - 1]} de ${fecha.year}';
}

// La variante local carga los símbolos en memoria, incluso sin MaterialApp.
final _hora = _crearFormatoHora();
DateFormat _crearFormatoHora() {
  initializeDateFormatting('es_EC');
  return DateFormat('h:mm a', 'es_EC');
}

String formatearHora(DateTime f) {
  return _hora
      .format(f)
      .toUpperCase()
      .replaceAll(RegExp(r'[.\s\u00a0\u202f]'), '')
      .replaceFirstMapped(RegExp(r'[AP]M'), (m) => ' ${m[0]}');
}

String _capital(String s) => s[0].toUpperCase() + s.substring(1);
String formatearFechaLarga(DateTime f) =>
    '${_capital(diasSemana[f.weekday - 1])} ${f.day} de ${meses[f.month - 1]}';
String formatearFechaCorta(DateTime f) =>
    '${_capital(diasSemana[f.weekday - 1].substring(0, 3))} ${f.day} ${meses[f.month - 1].substring(0, 3)}';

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
