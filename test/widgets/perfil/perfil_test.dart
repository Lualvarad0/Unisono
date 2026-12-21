import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/ejercicio.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/screens/perfil/perfil_screen.dart';
import 'package:app_alabanzas/screens/perfil/editar_perfil_screen.dart';
import 'package:app_alabanzas/screens/perfil/instrumentos_voz_screen.dart';
import 'package:app_alabanzas/screens/perfil/lectura_canciones_screen.dart';
import 'package:app_alabanzas/screens/perfil/apariencia_screen.dart';
import 'package:app_alabanzas/screens/perfil/acerca_de_screen.dart';
import 'package:app_alabanzas/screens/equipo/equipo_screen.dart';
import 'package:app_alabanzas/widgets/linea_chordpro_widget.dart';

const yo = Miembro(
    id: '1',
    uid: 'u',
    nombre: 'Ana',
    apellido: 'Sol',
    instrumento: 'Guitarra',
    ordenInstrumento: 2,
    roles: [RolMiembro.lider, RolMiembro.cantante]);

class _Info extends Fake implements UserInfo {
  _Info(this.providerId);
  @override
  final String providerId;
}

class _Usuario extends Fake implements User {
  _Usuario(this.id);
  final String id;
  @override
  String get uid => 'u';
  @override
  String get email => 'ana@example.com';
  @override
  List<UserInfo> get providerData => [_Info(id)];
}

class _Sesion extends Fake implements AutenticacionService {
  _Sesion(String id) : usuarioActual = _Usuario(id);
  @override
  final User usuarioActual;
}

class _Datos<T> extends Fake implements Repositorio<T> {
  _Datos(this.lista);
  final List<T> lista;
  @override
  Stream<List<T>> watchAll() => Stream.value(lista);
}

class _Miembros extends Fake implements MiembroRepository {
  Miembro actual = yo;
  @override
  Future<Miembro?> buscarPorUid(String uid) async => actual;
  @override
  Future<Miembro?> fetchById(String id) async => actual;
  @override
  Future<void> actualizar(String id, Miembro item) async {
    actual = item;
  }

  @override
  Stream<List<Miembro>> watchAll() => Stream.value(
      [actual, const Miembro(id: '2', nombre: 'David', roles: [])]);
}

void main() {
  late _Miembros repo;
  late PreferenciasService prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'Unísono',
        packageName: 'test',
        version: '0.3.11',
        buildNumber: '1',
        buildSignature: '');
    prefs = await PreferenciasService.cargar();
    repo = _Miembros();
  });
  Future<void> montar(WidgetTester t, Widget pagina,
      {bool servicio = false,
      bool oscuro = false,
      String id = 'google.com'}) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: prefs),
          Provider<AutenticacionService>.value(value: _Sesion(id)),
          Provider<Equipo>.value(
              value: const Equipo(
                  id: 'e',
                  nombre: 'Emmanuel',
                  codigo: 'ABC123',
                  creadoPorUid: 'u')),
          Provider<MiembroRepository>.value(value: repo),
          Provider<Repositorio<Miembro>>.value(value: repo),
          Provider<Repositorio<Ejercicio>>.value(
              value: _Datos(
                  const [Ejercicio(id: 'a', titulo: 'Voz', autorUid: 'u')])),
          Provider<Repositorio<Cancion>>.value(
              value: _Datos(const [
            Cancion(
                id: 'c',
                titulo: 'Luz',
                tonoOriginal: 'Am',
                contenidoChordPro: 'Luz')
          ])),
          Provider<Repositorio<Actividad>>.value(
              value: _Datos([
            if (servicio)
              Actividad(
                  id: 'a',
                  nombre: 'Servicio de domingo',
                  fecha: DateTime.now().add(const Duration(days: 1)),
                  setlist: const [
                    SetlistEntry(
                        cancionId: 'c',
                        orden: 0,
                        cantanteId: '1',
                        tonoAsignado: 2),
                    SetlistEntry(
                        cancionId: 'c',
                        orden: 1,
                        cantanteId: '2',
                        tonoAsignado: 2)
                  ])
          ]))
        ],
        child: MaterialApp(
            theme: oscuro ? AppTheme.dark : AppTheme.light,
            builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
                child: child!),
            home: pagina)));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    final f = find.text(texto).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('Servicio, tono, turnos reales y cuenta de Google', (t) async {
    await montar(t, const PerfilScreen(), servicio: true);
    for (final texto in [
      'TU PRÓXIMO SERVICIO',
      '🎤 Cantas 1',
      '🎼 Tonos Bm',
      'Google',
      '1 del líder'
    ]) {
      expect(find.text(texto), findsOneWidget);
    }
    expect(find.text('Guitarra'), findsNWidgets(2));
    expect(find.textContaining('Guitarra en'), findsNothing);
    expect(find.text('Ajustes del equipo'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Sin servicio ni permisos de líder, correo en oscuro', (t) async {
    repo.actual = yo.copyWith(roles: [RolMiembro.musico]);
    await montar(t, const PerfilScreen(), oscuro: true, id: 'password');
    expect(find.text('TU PRÓXIMO SERVICIO'), findsNothing);
    expect(find.text('Ajustes del equipo'), findsNothing);
    expect(find.text('Correo'), findsOneWidget);
    await tocar(t, 'Cuenta y acceso');
    expect(find.text('Cambiar contraseña'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Teléfono conserva los demás campos', (t) async {
    await montar(t, const EditarPerfilScreen(miembro: yo));
    expect(find.text('Cambiar contraseña'), findsNothing);
    await tocar(t, 'Teléfono');
    await t.enterText(find.byType(TextField), '555 123');
    await tocar(t, 'Guardar');
    expect(repo.actual.telefono, '555 123');
    expect(repo.actual.ordenInstrumento, 2);
    expect(repo.actual.roles, yo.roles);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Cambiar el nivel respeta el puesto del líder', (t) async {
    await montar(t, const InstrumentosVozScreen(miembro: yo));
    await tocar(t, 'Guitarra');
    await tocar(t, 'Avanzado');
    await tocar(t, 'Guardar');
    expect(repo.actual.nivelInstrumento, NivelInstrumento.avanzado);
    expect(repo.actual.ordenInstrumento, 2);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Lectura ajusta la escala de la muestra', (t) async {
    await montar(t, const LecturaCancionesScreen());
    double escala() =>
        t.widget<LineaChordProWidget>(find.byType(LineaChordProWidget)).escala;
    final antes = escala();
    await tocar(t, 'A+');
    expect(escala(), greaterThan(antes));
    expect(prefs.escalaTextoCancion, escala());
    await tocar(t, 'Mostrar acordes');
    expect(find.text('G'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Tema oscuro', (t) async {
    await montar(t, const AparienciaScreen());
    await tocar(t, 'Oscuro');
    expect(prefs.temaModo, ThemeMode.dark);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Licencias y versión instalada', (t) async {
    await montar(t, const AcercaDeScreen());
    expect(find.text('Versión 0.3.11'), findsOneWidget);
    await tocar(t, 'Licencias');
    expect(find.byType(LicensePage), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Equipo distingue faltantes y pendientes', (t) async {
    await montar(t, const EquipoScreen(), oscuro: true);
    expect(find.text('Invitación pendiente'), findsOneWidget);
    expect(find.text('Ana Sol (tú)'), findsOneWidget);
    final cuadro =
        t.widget<Container>(find.byKey(const ValueKey('instrumento-Bajo')));
    expect((cuadro.decoration as BoxDecoration).color, const Color(0xfffff4e0));
    await t.pumpWidget(const SizedBox.shrink());
  });
}
