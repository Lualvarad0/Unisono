import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';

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
      for (final opcion in ['Cancelar', 'Fuera', 'Eliminar']) {
        final resultado = confirmar(ctx,
            titulo: '¿Eliminar?',
            mensaje: 'No se puede deshacer.',
            textoConfirmar: 'Eliminar',
            tipo: TipoDialogo.destructivo);
        await t.pumpAndSettle();
        expect(
            t.widget<FilledButton>(find.byType(FilledButton)).style!.backgroundColor!.resolve({}),
            AppTheme.peligro);
        if (opcion == 'Fuera') {
          await t.tapAt(const Offset(4, 4));
        } else {
          await t.tap(find.text(opcion));
        }
        await t.pumpAndSettle();
        expect(await resultado, opcion == 'Eliminar');
      }
    });
  }
}
