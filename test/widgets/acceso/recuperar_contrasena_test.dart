import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/screens/acceso/recuperar_contrasena_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';

class _Sesion extends Fake implements AutenticacionService {
  @override
  Future<void> recuperarContrasena({required String email}) async {}
}

Widget _app(AutenticacionService sesion) {
  return Provider<AutenticacionService>.value(
    value: sesion,
    child: MaterialApp(
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
      home: const RecuperarContrasenaScreen(),
    ),
  );
}

void main() {
  testWidgets(
      'Después de enviar se ve "Revisa tu correo" y "Reenviar" se habilita a los 45 s',
      (tester) async {
    await tester.pumpWidget(_app(_Sesion()));

    await tester.enterText(find.byType(TextField), 'ana@ejemplo.com');
    await tester.tap(find.text('Enviar instrucciones'));
    await tester.pumpAndSettle();

    expect(find.text('Revisa tu correo'), findsOneWidget);
    expect(find.textContaining('Reenviar en 0:45'), findsOneWidget);

    await tester.pump(const Duration(seconds: 45));

    expect(find.text('Reenviar'), findsOneWidget);
  });
}
