import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/widgets/tira_semana.dart';
import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';

void main() {
  final hoy = DateTime(2026, 12, 19, 23);
  test('Cuenta alabanzas y días de calendario', () {
    expect(cantidadAlabanzas(1), '1 alabanza');
    expect(cantidadAlabanzas(2), '2 alabanzas');
    expect(etiquetaRelativa(hoy, hoy), 'Hoy');
    expect(etiquetaRelativa(DateTime(2026, 12, 20), hoy), 'Mañana');
    expect(etiquetaRelativa(DateTime(2026, 12, 25), hoy), 'En 6 días');
    expect(etiquetaRelativa(DateTime(2026, 12, 26), hoy), isNull);
  });
  for (final oscuro in [true, false]) {
    testWidgets('Semana del 14 al 20 con texto ampliado, oscuro=$oscuro', (t) async {
      final domingo = DateTime(2026, 12, 20);
      DateTime? elegido;
      await t.pumpWidget(MaterialApp(
          theme: oscuro ? ThemeData.dark() : ThemeData.light(),
          home: Scaffold(
              body: MediaQuery(
                  data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
                  child: Center(
                      child: SizedBox(
                          width: 328,
                          child: TiraSemana(
                              hoy: hoy,
                              diasConActividad: {domingo},
                              onDiaSeleccionado: (d) => elegido = d)))))));
      for (int i = 14; i <= 20; i++) {
        expect(find.text('$i'), findsOneWidget);
      }
      expect(find.bySemanticsLabel(RegExp('sábado 19.*hoy')), findsOneWidget);
      expect(find.byKey(ValueKey(domingo)), findsOneWidget);
      await t.tap(find.text('20'));
      expect(elegido, domingo);
    });
  }
}
