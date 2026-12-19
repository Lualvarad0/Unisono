import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/widgets/selector_cuando.dart';

void main() {
  setUpAll(() async {
    final raiz = Platform.environment['FLUTTER_ROOT']!;
    final fuente = File('$raiz/bin/cache/artifacts/material_fonts/roboto-regular.ttf');
    await (FontLoader('Roboto')
          ..addFont(fuente.readAsBytes().then((bytes) => ByteData.sublistView(bytes))))
        .load();
  });
  for (final tema in Brightness.values) {
    testWidgets('Día con actividad, hora frecuente, aceptar y cancelar $tema', (t) async {
      DateTime? resultado;
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          locale: const Locale('es', 'EC'),
          supportedLocales: const [Locale('es', 'EC')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(brightness: tema),
          builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!),
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      onPressed: () async {
                        resultado = await elegirCuando(ctx,
                            inicial: DateTime(2026, 12, 19, 21, 7),
                            diasConActividad: {DateTime(2026, 12, 27)},
                            horasFrecuentes: const [TimeOfDay(hour: 19, minute: 0)]);
                      },
                      child: const Text('Abrir'))))));
      Future<void> tocar(String s) async {
        await t.tap(find.text(s));
        await t.pumpAndSettle();
      }

      await t.pumpAndSettle();
      await tocar('Abrir');
      expect(find.byKey(const ValueKey('actividad-27')), findsOneWidget);
      await tocar('27');
      expect(find.text('Domingo 27 de diciembre · 9:07 PM'), findsOneWidget);
      await tocar('Hora');
      await tocar('7:00 PM');
      expect(find.text('Domingo 27 de diciembre · 7:00 PM'), findsOneWidget);
      await tocar('Listo');
      expect(resultado, DateTime(2026, 12, 27, 19));
      await tocar('Abrir');
      await t.tapAt(const Offset(5, 4));
      await t.pumpAndSettle();
      expect(resultado, isNull);
    });
  }
}
