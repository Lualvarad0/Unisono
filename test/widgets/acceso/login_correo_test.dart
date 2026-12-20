import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/screens/acceso/login_correo_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';

class _SesionLenta extends Fake implements AutenticacionService {
  int llamadas = 0;
  final completador = Completer<void>();

  @override
  Future<void> iniciarSesion({required String email, required String contrasena}) async {
    llamadas++;
    await completador.future;
  }
}

Widget _app(AutenticacionService sesion) {
  return Provider<AutenticacionService>.value(
    value: sesion,
    child: MaterialApp(
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
      home: const LoginCorreoScreen(),
    ),
  );
}

void main() {
  testWidgets(
      'Mientras entra el botón dice "Entrando…" y un segundo toque no repite la llamada',
      (tester) async {
    final sesion = _SesionLenta();
    await tester.pumpWidget(_app(sesion));

    final campos = find.byType(TextFormField);
    await tester.enterText(campos.at(0), 'ana@ejemplo.com');
    await tester.enterText(campos.at(1), 'secreta123');

    await tester.tap(find.text('Entrar'));
    await tester.pump();

    expect(find.text('Entrando…'), findsOneWidget);
    expect(sesion.llamadas, 1);

    // El botón queda deshabilitado mientras `_enviando` es true — un
    // segundo toque no debe disparar otra llamada al servicio.
    await tester.tap(find.text('Entrando…'));
    await tester.pump();
    expect(sesion.llamadas, 1);

    sesion.completador.complete();
    await tester.pumpAndSettle();
  });
}
