import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/widgets/hoja_tono.dart';
import 'package:app_alabanzas/services/chordpro/paleta_acordes.dart';

void main() {
  test('Dominantes y relativos', () {
    expect(acordesCercanos('Am'), ['E7', 'B7', 'G', 'D', 'Am7']);
    expect(acordesCercanos('Em').first, 'B7');
    expect(sugerirTono('Am F C G Am'.split(' '), 'C'), 'Am');
    expect(sugerirTono('C G Am F C'.split(' '), 'Am'), 'C');
    expect(cambiarTono('[Am]', 'Am', 'Bm', transponer: true), '[Bm]');
    expect(transponerTono('Am', 2), 'Bm');
    expect(transponerTono('F#m', 1), 'Gm');
    expect(relativo('G'), 'Em');
  });
  testWidgets('Propone La menor', (t) async {
    await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: HojaTono(inicial: 'C'))));
    await t.tap(find.text('Menor'));
    await t.pumpAndSettle();
    expect(find.text('Elegido: La menor (Am)'), findsOneWidget);
  });
}
