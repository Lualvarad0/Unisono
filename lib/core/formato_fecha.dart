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
