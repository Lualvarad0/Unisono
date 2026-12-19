import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/formato_fecha.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:app_alabanzas/screens/contenido/home_screen.dart';
import 'package:app_alabanzas/widgets/tira_semana.dart';

class _Repo<T> extends Fake implements Repositorio<T> {
  _Repo(this.datos);
  final List<T> datos;
  @override
  Stream<List<T>> watchAll() => Stream.value(datos);
}

Provider<Repositorio<T>> _lista<T>(List<T> datos) =>
    Provider<Repositorio<T>>.value(value: _Repo(datos));

class _Sesion extends Fake implements AutenticacionService {
  @override
  Null get usuarioActual => null;
}

class _Red extends Fake implements ConectividadService {
  _Red(this.enLinea);
  final bool? enLinea;
  @override
  Stream<bool> watchEnLinea() =>
      enLinea == null ? Stream.error(StateError('Consulta rechazada')) : Stream.value(enLinea!);
}

/// Monta Inicio con los providers mínimos. El miembro "actual" (el que
/// resuelve el `uid` de la sesión) siempre queda en `null` — ver
/// `_Sesion` — así que el título dinámico siempre usa "es" en vez de
/// "tocas en"; no hace falta un `MiembroRepository` falso para eso.
Widget _app(List<Actividad> actividades,
    {List<Cancion> canciones = const [],
    List<Miembro> miembros = const [Miembro(id: 'm', nombre: 'Daniel', roles: [])],
    bool? enLinea = true,
    VoidCallback? onModoEnVivo}) {
  return MultiProvider(
      providers: [
        Provider<AutenticacionService>.value(value: _Sesion()),
        Provider<ConectividadService>.value(value: _Red(enLinea)),
        Provider<Equipo>.value(
            value: const Equipo(id: '1', nombre: 'Equipo', codigo: 'A', creadoPorUid: 'u')),
        _lista<Artista>([]),
        _lista<Ritmo>([]),
        _lista(miembros),
        _lista(canciones),
        _lista(actividades),
      ],
      child: MaterialApp(
          builder: (c, child) =>
              MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true), child: child!),
          home: Scaffold(
              body: HomeScreen(onRepertorio: () {}, onModoEnVivo: onModoEnVivo ?? () {}))));
}

/// Un momento futuro que cae en el mismo día civil que "ahora", sin
/// importar a qué hora corra el test — a diferencia de sumar horas fijas,
/// que puede cruzar la medianoche (CI corre en UTC y antes falló por
/// esto cerca de las 22:00 UTC).
DateTime _masTardeHoy() {
  final ahora = DateTime.now();
  final finDelDia = DateTime(ahora.year, ahora.month, ahora.day, 23, 59, 59);
  final propuesta = ahora.add(const Duration(hours: 2));
  return propuesta.isBefore(finDelDia) ? propuesta : finDelDia;
}

void main() {
  // Ahem tiene glifos cuadrados. Usamos la misma copia de Roboto en local y en CI
  // para comprobar los saltos de línea en un teléfono pequeño.
  setUpAll(() async {
    final fuente = File('test/fixtures/fonts/roboto-regular.ttf');
    await (FontLoader('Roboto')
          ..addFont(fuente.readAsBytes().then((bytes) => ByteData.sublistView(bytes))))
        .load();
  });

  for (final estado in <bool?>[true, false, null]) {
    final oscuro = estado != true;
    testWidgets('Inicio a 360 px con tres entradas y texto ampliado, conexión=$estado', (t) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      var enVivo = false;
      await t.pumpWidget(MultiProvider(
          providers: [
            Provider<AutenticacionService>.value(value: _Sesion()),
            Provider<ConectividadService>.value(value: _Red(estado)),
            Provider<Equipo>.value(
                value: const Equipo(id: '1', nombre: 'Equipo', codigo: 'A', creadoPorUid: 'u')),
            _lista<Artista>([]),
            _lista<Ritmo>([]),
            _lista([const Miembro(id: 'm', nombre: 'Daniel', roles: [])]),
            _lista([
              for (final i in [0, 1, 2])
                Cancion(id: '$i', titulo: 'Alabanza $i', tonoOriginal: 'D', contenidoChordPro: '')
            ]),
            _lista([
              Actividad(
                  id: '1',
                  nombre: 'Servicio',
                  fecha: DateTime.now().add(const Duration(days: 1)),
                  setlist: [
                    for (final i in [2, 0, 1])
                      SetlistEntry(cancionId: '$i', orden: i, cantanteId: 'm', tonoAsignado: 2)
                  ])
            ])
          ],
          child: MaterialApp(
              theme: ThemeData(
                  brightness: oscuro ? Brightness.dark : Brightness.light, fontFamily: 'Roboto'),
              builder: (c, child) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: const TextScaler.linear(1.3), disableAnimations: true),
                  child: child!),
              home: Scaffold(
                  body: MediaQuery(
                      data: const MediaQueryData(
                              size: Size(360, 800), textScaler: TextScaler.linear(1.3))
                          .copyWith(disableAnimations: true),
                      child:
                          HomeScreen(onRepertorio: () {}, onModoEnVivo: () => enVivo = true))))));
      await t.pumpAndSettle();
      expect(
          find.text(estado == null
              ? 'Estado no disponible'
              : estado
                  ? 'Al día'
                  : 'Sin conexión'),
          findsOneWidget);
      expect(find.text('canta Daniel'), findsNWidgets(3));
      expect(find.text('E'), findsNWidgets(3));
      expect(t.getTopLeft(find.text('Alabanza 0').first).dy,
          lessThan(t.getTopLeft(find.text('Alabanza 2').first).dy));
      expect(find.byType(TiraSemana), findsOneWidget);
      await t.tap(find.text('Iniciar en vivo'));
      expect(enVivo, isTrue);
      await t.tap(find.text('Ver mes'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  group('Título dinámico', () {
    testWidgets('sin servicios programados', (t) async {
      await t.pumpWidget(_app(const []));
      await t.pumpAndSettle();
      expect(find.text('No hay servicios programados'), findsWidgets);
    });

    testWidgets('hoy', (t) async {
      await t.pumpWidget(_app([
        Actividad(id: '1', nombre: 'Noche de alabanza', fecha: _masTardeHoy())
      ]));
      await t.pumpAndSettle();
      expect(find.text('Hoy es Noche de alabanza'), findsOneWidget);
    });

    testWidgets('mañana', (t) async {
      await t.pumpWidget(_app([
        Actividad(id: '1', nombre: 'Servicio', fecha: DateTime.now().add(const Duration(days: 1)))
      ]));
      await t.pumpAndSettle();
      expect(find.text('Mañana es Servicio'), findsOneWidget);
    });

    testWidgets('más adelante, con el nombre del día', (t) async {
      final fecha = DateTime.now().add(const Duration(days: 10));
      final dia = diasSemana[fecha.weekday - 1];
      final diaCapitalizado = '${dia[0].toUpperCase()}${dia.substring(1)}';
      await t.pumpWidget(_app([Actividad(id: '1', nombre: 'Servicio', fecha: fecha)]));
      await t.pumpAndSettle();
      expect(find.text('$diaCapitalizado es Servicio'), findsOneWidget);
    });
  });

  group('Cantidad de alabanzas', () {
    testWidgets('singular con una sola alabanza', (t) async {
      await t.pumpWidget(_app([
        Actividad(
            id: '1',
            nombre: 'Servicio',
            fecha: DateTime.now().add(const Duration(days: 1)),
            setlist: const [SetlistEntry(cancionId: '0', orden: 0, cantanteId: 'm')])
      ], canciones: const [
        Cancion(id: '0', titulo: 'Alabanza 0', tonoOriginal: 'D', contenidoChordPro: '')
      ]));
      await t.pumpAndSettle();
      expect(find.textContaining('1 alabanza'), findsOneWidget);
      expect(find.textContaining('1 alabanzas'), findsNothing);
    });

    testWidgets('plural con varias alabanzas', (t) async {
      await t.pumpWidget(_app([
        Actividad(
            id: '1',
            nombre: 'Servicio',
            fecha: DateTime.now().add(const Duration(days: 1)),
            setlist: [
              for (var i = 0; i < 9; i++) SetlistEntry(cancionId: '$i', orden: i, cantanteId: 'm')
            ])
      ], canciones: [
        for (var i = 0; i < 9; i++)
          Cancion(id: '$i', titulo: 'Alabanza $i', tonoOriginal: 'D', contenidoChordPro: '')
      ]));
      await t.pumpAndSettle();
      expect(find.textContaining('9 alabanzas'), findsOneWidget);
    });
  });

  testWidgets('la tarjeta muestra como máximo 3 alabanzas y "+N más"', (t) async {
    await t.pumpWidget(_app([
      Actividad(
          id: '1',
          nombre: 'Servicio',
          fecha: DateTime.now().add(const Duration(days: 1)),
          setlist: [
            for (var i = 0; i < 5; i++) SetlistEntry(cancionId: '$i', orden: i, cantanteId: 'm')
          ])
    ], canciones: [
      for (var i = 0; i < 5; i++)
        Cancion(id: '$i', titulo: 'Alabanza $i', tonoOriginal: 'D', contenidoChordPro: '')
    ]));
    await t.pumpAndSettle();
    expect(find.textContaining('Alabanza'), findsNWidgets(3));
    expect(find.textContaining('+2 más'), findsOneWidget);
  });

  testWidgets('la pastilla dice "En vivo ahora" cuando hay una sesión activa', (t) async {
    await t.pumpWidget(_app([
      Actividad(
          id: '1',
          nombre: 'Servicio',
          fecha: DateTime.now().add(const Duration(days: 1)),
          cancionActivaId: '0',
          setlist: const [SetlistEntry(cancionId: '0', orden: 0, cantanteId: 'm')])
    ], canciones: const [
      Cancion(id: '0', titulo: 'Alabanza 0', tonoOriginal: 'D', contenidoChordPro: '')
    ]));
    await t.pumpAndSettle();
    expect(find.text('En vivo ahora'), findsOneWidget);
  });

  testWidgets('con "reducir animaciones" no quedan animaciones corriendo', (t) async {
    await t.pumpWidget(_app([
      Actividad(
          id: '1',
          nombre: 'Servicio',
          fecha: DateTime.now().add(const Duration(days: 1)),
          setlist: const [SetlistEntry(cancionId: '0', orden: 0, cantanteId: 'm')])
    ], canciones: const [
      Cancion(id: '0', titulo: 'Alabanza 0', tonoOriginal: 'D', contenidoChordPro: '')
    ]));
    await t.pump();
    expect(t.hasRunningAnimations, isFalse);
    // Desmonta para no dejar ningún ticker real corriendo al terminar el test.
    await t.pumpWidget(const SizedBox());
  });
}
