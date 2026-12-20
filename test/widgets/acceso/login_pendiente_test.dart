import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/repositories/equipo_repository.dart';
import 'package:app_alabanzas/screens/acceso/elegir_equipo_screen.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

/// Simula "código no encontrado" a propósito: `_FormularioUnirse` llama
/// después a `MiembroRepository`, que usa `FirebaseFirestore.instance`
/// directo y no está inyectado por Provider — en este entorno de test, sin
/// `Firebase.initializeApp()`, esa llamada falla. Devolver `null` acá deja
/// que la verificación automática se dispare sola y se pruebe sin tocar
/// ese camino.
class _EquipoRepoSinResultado extends Fake implements EquipoRepository {
  @override
  Future<Equipo?> buscarPorCodigo(String codigo) async => null;
}

void main() {
  testWidgets(
      'Con un código pendiente, ElegirEquipo abre en modo unirse y se verifica sola',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = await PreferenciasService.cargar();
    await preferencias.guardarCodigoInvitacionPendiente('TR8K2P');

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<PreferenciasService>.value(value: preferencias),
        Provider<EquipoRepository>.value(value: _EquipoRepoSinResultado()),
      ],
      child: MaterialApp(
        builder: (c, child) =>
            MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
        home: ElegirEquipoScreen(onListo: () {}),
      ),
    ));
    await tester.pumpAndSettle();

    // El código llegó puesto solo, sin que nadie lo haya escrito a mano.
    expect(find.text('TR8K2P'), findsOneWidget);
    // Y la verificación ya corrió sola: el error de "código no encontrado"
    // aparece sin haber tocado "Continuar".
    expect(find.text('Ese código no corresponde a ningún equipo'), findsOneWidget);
  });
}
