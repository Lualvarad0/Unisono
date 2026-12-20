import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/formato_fecha.dart';

/// Semana local de lunes a domingo. Se construyen fechas de calendario
/// para que un cambio de horario no desplace la selección.
class TiraSemana extends StatelessWidget {
  const TiraSemana(
      {super.key,
      required this.diasConActividad,
      required this.onDiaSeleccionado,
      this.hoy,
      this.colorPuntoServicio});
  final Set<DateTime> diasConActividad;
  final ValueChanged<DateTime> onDiaSeleccionado;
  final DateTime? hoy;

  /// Color del punto (y, si se da, único acento) de los días con
  /// actividad que no son hoy. `null` (valor por defecto) mantiene el
  /// estilo original: píldora y texto azules — ver `_dia`.
  final Color? colorPuntoServicio;

  @override
  Widget build(BuildContext context) {
    final fecha = hoy ?? DateTime.now();
    final colores = Theme.of(context).colorScheme;
    return Material(
        color: colores.brightness == Brightness.dark ? colores.surfaceContainer : colores.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colores.outlineVariant)),
        child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(children: [
              for (int i = 1; i <= 7; i++)
                Expanded(
                    child: _dia(
                        context,
                        DateTime(fecha.year, fecha.month, fecha.day + i - fecha.weekday),
                        i == fecha.weekday))
            ])));
  }

  Widget _dia(BuildContext context, DateTime dia, bool actual) {
    final c = Theme.of(context).colorScheme;
    final azul = ColoresAviso.of(context);
    final personalizado = colorPuntoServicio != null;
    final tiene = diasConActividad.any((d) => DateUtils.isSameDay(d, dia));
    final colorTexto = actual
        ? Colors.white
        : (!personalizado && tiene)
            ? azul.infoTexto
            : c.onSurface;
    final colorPunto = actual ? Colors.white : (tiene ? (colorPuntoServicio ?? azul.infoTexto) : null);
    final nombre = diasSemana[dia.weekday - 1];
    final radio = BorderRadius.circular(10);
    return Semantics(
        button: true,
        selected: actual,
        label:
            '$nombre ${formatearFechaConAnio(dia)}${actual ? ", hoy" : ""}${tiene ? ", con actividad" : ""}',
        child: Ink(
            decoration: BoxDecoration(
                borderRadius: radio,
                color: actual
                    ? c.primary
                    : (!personalizado && tiene)
                        ? azul.infoSuave
                        : null),
            child: InkWell(
                borderRadius: radio,
                onTap: () => onDiaSeleccionado(dia),
                child: ExcludeSemantics(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(children: [
                          Text(nombre[0].toUpperCase(),
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: actual || (!personalizado && tiene)
                                      ? colorTexto
                                      : c.onSurfaceVariant)),
                          Text('${dia.day}',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w700, color: colorTexto)),
                          const SizedBox(height: 2),
                          SizedBox.square(
                              dimension: 5,
                              child: colorPunto == null
                                  ? null
                                  : DecoratedBox(
                                      key: ValueKey(dia),
                                      decoration:
                                          BoxDecoration(shape: BoxShape.circle, color: colorPunto)))
                        ]))))));
  }
}
