import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/repositories/actividad_repository.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/screens/actividades/setlists_screen.dart';
import 'package:app_alabanzas/screens/actividades/agregar_actividad_screen.dart';

class _Usuario extends Fake implements User {
  @override
  String get uid => 'u';
}

class _Sesion extends Fake implements AutenticacionService {
  @override
  User get usuarioActual => _Usuario();
}

class _Miembros extends Fake implements MiembroRepository {
  @override
  Future<Miembro?> buscarPorUid(String uid) async =>
      const Miembro(id: 'm', nombre: 'David', roles: [RolMiembro.lider]);
}

class _Repo<T> extends Fake implements Repositorio<T> {
  _Repo(this.valores);
  final List<T> valores;
  @override
  Future<List<T>> fetchAll() async => valores;
  @override
  Stream<List<T>> watchAll() => Stream.value(valores);
}

Provider<Repositorio<T>> _lista<T>(List<T> l) => Provider<Repositorio<T>>.value(value: _Repo(l));

class _Actividades extends Fake implements ActividadRepository {
  final canal = StreamController<List<Actividad>>.broadcast();
  Actividad? actual =
      Actividad(id: 'abc', nombre: 'Culto', fecha: DateTime.now().add(const Duration(days: 2)));
  int borrados = 0;
  @override
  Stream<List<Actividad>> watchAll() async* {
    yield [actual!];
    yield* canal.stream;
  }

  @override
  Future<List<Actividad>> fetchAll() async => [actual!];
  @override
  Future<Actividad?> eliminarSiInactiva(String id) async {
    borrados++;
    final anterior = actual;
    actual = null;
    canal.add([]);
    return anterior;
  }

  @override
  Future<String> crear(Actividad item, {String? id}) async {
    expect(id, 'abc');
    actual = item;
    canal.add([item]);
    return id!;
  }
}

Future<_Actividades> _montar(WidgetTester t, Widget pagina, {bool vivo = false}) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final repo = _Actividades();
  if (vivo) repo.actual = repo.actual!.copyWith(cancionActivaId: '1');
  addTearDown(repo.canal.close);
  await t.pumpWidget(MultiProvider(providers: [
    Provider<AutenticacionService>.value(value: _Sesion()),
    Provider<MiembroRepository>.value(value: _Miembros()),
    Provider<ActividadRepository>.value(value: repo),
    Provider<Repositorio<Actividad>>.value(value: repo),
    Provider<Equipo>.value(
        value: const Equipo(id: 'e', nombre: 'Equipo', codigo: 'abc', creadoPorUid: 'u')),
    ChangeNotifierProvider.value(value: await PreferenciasService.cargar()),
    _lista<Miembro>([]),
    _lista<PlantillaSetlist>([]),
    _lista(const [Ritmo(id: 'r', nombre: 'Adoración')]),
    _lista(const [
      Cancion(
          id: '1',
          titulo: 'Primera',
          tonoOriginal: 'D',
          contenidoChordPro: '[D]Canto',
          ritmoId: 'r'),
      Cancion(id: '2', titulo: 'Segunda', tonoOriginal: 'E', contenidoChordPro: '')
    ])
  ], child: MaterialApp(home: pagina)));
  await t.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('Filtro, vista rápida y agregar sin cerrar', (t) async {
    await _montar(t, const AgregarActividadScreen());
    await t.tap(find.byTooltip('Agregar a Adoración'));
    await t.pumpAndSettle();
    expect(find.text('Primera'), findsOneWidget);
    expect(find.text('Segunda'), findsNothing);
    await t.tap(find.text('Ver todo el repertorio'));
    await t.pumpAndSettle();
    expect(find.text('Segunda'), findsOneWidget);
    await t.longPress(find.text('Primera'));
    await t.pumpAndSettle();
    expect(find.text('Estructura'), findsOneWidget);
    await t.ensureVisible(find.text('Elegir'));
    await t.tap(find.text('Elegir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Agregar y otra'));
    await t.pumpAndSettle();
    expect(find.text('Agregada'), findsOneWidget);
    expect(find.text('Ya está en este setlist'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });
  for (final vivo in [false, true]) {
    testWidgets('Deslizar y deshacer, en vivo=$vivo', (t) async {
      final repo = await _montar(t, const SetlistsScreen(), vivo: vivo);
      final original = repo.actual;
      await t.drag(find.byType(Dismissible), const Offset(-300, 0));
      await t.pumpAndSettle();
      if (vivo) {
        expect(repo.borrados, 0);
        expect(find.text('Termina el modo en vivo antes de eliminarla'), findsOneWidget);
      } else {
        expect(repo.actual, isNull);
        await t.tap(find.text('Deshacer'));
        await t.pumpAndSettle();
      }
      expect(repo.actual, original);
    });
  }
}
