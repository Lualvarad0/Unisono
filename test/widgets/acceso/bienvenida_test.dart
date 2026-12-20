import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_alabanzas/screens/acceso/codigo_invitacion_screen.dart';
import 'package:app_alabanzas/screens/acceso/crear_cuenta_screen.dart';
import 'package:app_alabanzas/screens/acceso/login_screen.dart';
import 'package:app_alabanzas/screens/acceso/splash_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

class _SinSesion extends Fake implements AutenticacionService {
  @override
  Stream<User?> get estadoDeSesion => Stream<User?>.value(null);
}

Widget _app(PreferenciasService preferencias) {
  return MultiProvider(
    providers: [
      Provider<AutenticacionService>.value(value: _SinSesion()),
      ChangeNotifierProvider<PreferenciasService>.value(value: preferencias),
    ],
    child: MaterialApp(
      builder: (c, child) =>
          MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
      home: const SplashScreen(),
    ),
  );
}

/// La franja de Bienvenida mide 540 de alto fijo más la hoja de abajo — en
/// el tamaño de prueba por defecto (800x600) no entra todo y los botones
/// de la hoja quedan fuera del área visible.
void _agrandarPantallaDePrueba(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('"Tengo una invitación" abre CodigoInvitacionScreen', (tester) async {
    _agrandarPantallaDePrueba(tester);
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tengo una invitación'));
    await tester.pumpAndSettle();

    expect(find.byType(CodigoInvitacionScreen), findsOneWidget);
  });

  testWidgets('"Ya tengo cuenta" abre LoginScreen', (tester) async {
    _agrandarPantallaDePrueba(tester);
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ya tengo cuenta'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('"Crear equipo" guarda la intención y abre CrearCuentaScreen', (tester) async {
    _agrandarPantallaDePrueba(tester);
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await tester.pumpWidget(_app(preferencias));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Crear equipo'));
    await tester.pumpAndSettle();

    expect(find.byType(CrearCuentaScreen), findsOneWidget);
    expect(preferencias.intencionCrearEquipoPendiente, isTrue);
  });
}
