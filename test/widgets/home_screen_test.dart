import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app_alabanzas/core/firestore/repositorio.dart';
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

void main() {
  // Ahem tiene glifos cuadrados. Usamos la fuente de texto incluida en el SDK
  // para comprobar los saltos de línea en un teléfono pequeño.
  setUpAll(() async {
    final raiz = Platform.environment['FLUTTER_ROOT']!;
    final fuente = File('$raiz/bin/cache/artifacts/material_fonts/roboto-regular.ttf');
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
              home: Scaffold(
                  body: MediaQuery(
                      data: const MediaQueryData(
                          size: Size(360, 800), textScaler: TextScaler.linear(1.3)),
                      child:
                          HomeScreen(onRepertorio: () {}, onModoEnVivo: () => enVivo = true))))));
      await t.pumpAndSettle();
      expect(
          find.text(estado == null
              ? 'Estado no disponible'
              : oscuro
                  ? 'Sin conexión · offline listo'
                  : 'Al día'),
          findsOneWidget);
      expect(find.text('Canta Daniel'), findsNWidgets(3));
      expect(find.text('E'), findsNWidgets(3));
      expect(t.getTopLeft(find.text('Alabanza 0').first).dy,
          lessThan(t.getTopLeft(find.text('Alabanza 2').first).dy));
      expect(t.getBottomLeft(find.byType(TiraSemana)).dy, lessThan(720));
      await t.tap(find.text('Iniciar en vivo'));
      expect(enVivo, isTrue);
      await t.tap(find.text('Ver mes'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
