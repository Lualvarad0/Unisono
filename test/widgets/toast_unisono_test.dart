import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/widgets/toast_unisono.dart';

void main() {
  for (final oscuro in [true, false]) {
    testWidgets('Avisos con tema oscuro = $oscuro', (t) async {
      t.view.physicalSize = const Size(360, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(MaterialApp(
          theme: oscuro ? ThemeData.dark() : ThemeData.light(),
          home: const Scaffold(body: Text('Inicio'))));
      final ctx = t.element(find.text('Inicio'));
      var pulsado = false;
      mostrarToast(ctx, 'Primero');
      await t.pumpAndSettle();
      mostrarToast(ctx, 'Segundo.', textoAccion: 'Ver', onAccion: () => pulsado = true);
      await t.pumpAndSettle();
      expect(find.text('Primero'), findsNothing);
      expect(find.text('Segundo'), findsOneWidget);
      await t.tap(find.text('Ver'));
      await t.pumpAndSettle();
      expect(pulsado, isTrue);
    });
  }
}
