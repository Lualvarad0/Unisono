import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/screens/perfil/perfil_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

class _Sesion extends Fake implements AutenticacionService {
  @override
  Null get usuarioActual => null;

  @override
  Future<void> cerrarSesion() async {}
}

class _MiembrosVacio extends Fake implements Repositorio<Miembro> {
  @override
  Stream<List<Miembro>> watchAll() => Stream.value(const []);
}

class _SinConexion extends Fake implements ConectividadService {
  @override
  Stream<bool> watchEnLinea() => Stream.value(false);
}

void main() {
  setUpAll(() {
    // Evita que `PerfilScreen` intente bajar la tipografía por red en los
    // tests — sin esto, `GoogleFonts` puede quedar esperando una respuesta
    // que nunca llega en este entorno.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Sin conexión, la hoja de "Cerrar sesión" muestra el aviso ámbar', (tester) async {
    // La lista de opciones de Perfil es más alta que el tamaño de prueba
    // por defecto (800x600) — sin esto, "Cerrar sesión" queda fuera del
    // área visible (offstage) y ningún finder lo encuentra.
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<AutenticacionService>.value(value: _Sesion()),
        Provider<Repositorio<Miembro>>.value(value: _MiembrosVacio()),
        Provider<ConectividadService>.value(value: _SinConexion()),
        Provider<Equipo>.value(
          value: const Equipo(id: '1', nombre: 'Alabanza Central', codigo: 'A', creadoPorUid: 'u'),
        ),
        ChangeNotifierProvider<PreferenciasService>.value(value: preferencias),
      ],
      child: MaterialApp(
        builder: (c, child) =>
            MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
        home: const PerfilScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cerrar sesión?'), findsOneWidget);
    expect(
      find.text(
        'No tienes conexión. Lo que cambiaste sin internet puede no haberse enviado todavía.',
      ),
      findsOneWidget,
    );
  });
}
