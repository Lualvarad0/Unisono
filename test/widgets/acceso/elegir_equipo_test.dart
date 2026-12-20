import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_alabanzas/screens/acceso/elegir_equipo_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

class _UsuarioFalso extends Fake implements User {
  @override
  String? get email => 'ana@ejemplo.com';
}

class _Sesion extends Fake implements AutenticacionService {
  bool cerrada = false;

  @override
  User? get usuarioActual => _UsuarioFalso();

  @override
  Future<void> cerrarSesion() async => cerrada = true;
}

Widget _app(PreferenciasService preferencias, AutenticacionService sesion) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<PreferenciasService>.value(value: preferencias),
      Provider<AutenticacionService>.value(value: sesion),
    ],
    child: MaterialApp(
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
      home: ElegirEquipoScreen(onListo: () {}),
    ),
  );
}

void main() {
  testWidgets('En modo elegir aparece "Usar otra cuenta"', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias, _Sesion()));
    await tester.pumpAndSettle();

    expect(find.text('Usar otra cuenta'), findsOneWidget);
  });

  testWidgets('El botón atrás del sistema abre el diálogo y no cierra la app', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias, _Sesion()));
    await tester.pumpAndSettle();

    final navegador = tester.state<NavigatorState>(find.byType(Navigator));
    // `maybePop()` devuelve `true` cuando el back ya quedó atendido (acá,
    // por el diálogo) — no significa que se haya sacado la pantalla de la
    // pila. Lo que importa es que ElegirEquipoScreen sigue montada.
    final manejado = await navegador.maybePop();
    await tester.pumpAndSettle();

    expect(manejado, isTrue);
    expect(find.text('¿Usar otra cuenta?'), findsOneWidget);
    expect(find.byType(ElegirEquipoScreen), findsOneWidget);
  });
}
