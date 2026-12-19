import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/screens/actividades/detalle_actividad_screen.dart';
import 'package:app_alabanzas/screens/actividades/entrada_sheet.dart';
import 'package:app_alabanzas/repositories/actividad_repository.dart';
import 'package:provider/provider.dart';

class _Repo extends Fake implements ActividadRepository {}

void main() {
  setUpAll(() async {
    final raiz = Platform.environment['FLUTTER_ROOT']!;
    final fuente = File('$raiz/bin/cache/artifacts/material_fonts/roboto-regular.ttf');
    await (FontLoader('Roboto')
          ..addFont(fuente.readAsBytes().then((bytes) => ByteData.sublistView(bytes))))
        .load();
  });
  for (final tema in Brightness.values) {
    for (final (pasada, lider) in [(false, false), (true, false), (false, true)]) {
      testWidgets('Detalle $tema, pasada=$pasada, líder=$lider', (t) async {
        final a = Actividad(
            id: 'id',
            nombre: 'Vigilia de Caballeros',
            fecha: DateTime.now().add(Duration(days: pasada ? -1 : 1)),
            setlist: const [SetlistEntry(cancionId: '1', orden: 0, cantanteId: '')]);
        t.view.physicalSize = const Size(360, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(
            theme: ThemeData(brightness: tema),
            builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!),
            home: Provider<ActividadRepository>.value(
                value: _Repo(),
                child: DetalleSetlist(
                    actividad: a,
                    yo: Miembro(
                        id: 'm',
                        nombre: 'Luis',
                        roles: [lider ? RolMiembro.lider : RolMiembro.musico]),
                    catalogo: const CatalogoSetlist([
                      Cancion(
                          id: '1',
                          titulo: 'Bueno es Dios medley',
                          tonoOriginal: 'G#',
                          contenidoChordPro: '')
                    ], [], [], [])))));
        expect(find.text('Iniciar en vivo'), lider ? findsOneWidget : findsNothing);
        if (pasada) {
          expect(find.text('Ya pasó'), findsOneWidget);
          expect(find.text('Duplicar para un nuevo servicio'), findsOneWidget);
        } else {
          expect(find.textContaining('Falta asignar cantante', findRichText: true), findsOneWidget);
          await t.tap(find.text('Asignar'));
          await t.pumpAndSettle();
          expect(find.text('¿Quién canta?'), findsOneWidget);
          expect(t.getSize(find.byType(BottomSheet)).height, lessThan(540));
          expect(find.text('Guardar').hitTestable(), findsOneWidget);
          if (tema == Brightness.dark) {
            final temaHoja = Theme.of(t.element(find.text('Cancelar')));
            final color = temaHoja.colorScheme.primary;
            expect(
                (color.computeLuminance() + 0.05) /
                    (temaHoja.colorScheme.surfaceContainerHigh.computeLuminance() + 0.05),
                greaterThan(4.5));
          }
        }
      });
    }
  }
}
