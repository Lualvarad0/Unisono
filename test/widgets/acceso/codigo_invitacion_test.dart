import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_alabanzas/screens/acceso/codigo_invitacion_screen.dart';
import 'package:app_alabanzas/screens/acceso/login_screen.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

Widget _app(PreferenciasService preferencias) {
  return ChangeNotifierProvider<PreferenciasService>.value(
    value: preferencias,
    child: MaterialApp(
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
      home: const CodigoInvitacionScreen(),
    ),
  );
}

void main() {
  testWidgets('Solo deja letras/números válidos del alfabeto del código, en mayúscula',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias));

    // "1", "0" y "!" no son parte de EquipoRepository.caracteresCodigo.
    await tester.enterText(find.byType(TextField), 'ab1!2cd3');
    await tester.pump();

    expect(find.text('AB2CD3'), findsOneWidget);
  });

  testWidgets('"Pegar" llena las casillas con lo filtrado del portapapeles', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.getData') {
        return {'text': 'xy9!9zz'};
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(_app(preferencias));
    await tester.tap(find.text('Pegar'));
    await tester.pumpAndSettle();

    expect(find.text('XY99ZZ'), findsOneWidget);
  });

  testWidgets('Con 6 caracteres "Continuar" se activa, guarda el código y abre Iniciar sesión',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias));

    await tester.enterText(find.byType(TextField), 'TR8K2');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'TR8K2P');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();

    expect(preferencias.codigoInvitacionPendiente, 'TR8K2P');
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
