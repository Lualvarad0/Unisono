import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:app_alabanzas/widgets/linea_chordpro_widget.dart';

void main() {
  testWidgets(
    'muestra el acorde y no corta la palabra "Dios" en dos aunque el '
    'ancho sea chico',
    (tester) async {
      const fuente = '''
{start_of_verse}
Bueno es D[G#]ios
{end_of_verse}
''';
      final linea = ChordProParser.parse(fuente).secciones[0].lineas[0];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 200,
                child: LineaChordProWidget(linea: linea),
              ),
            ),
          ),
        ),
      );

      expect(find.text('G#'), findsOneWidget);
      expect(find.text('D'), findsOneWidget);
      expect(find.text('ios'), findsOneWidget);

      // "D" e "ios" son piezas de la misma palabra ("Dios") y viajan en
      // el mismo Row atómico: nunca pueden terminar en líneas (filas del
      // Wrap) distintas, ni siquiera con un ancho angosto que fuerce el
      // wrap en otras palabras.
      final yDe = tester.getTopLeft(find.text('D')).dy;
      final yIos = tester.getTopLeft(find.text('ios')).dy;
      expect(yDe, yIos);
    },
  );

  testWidgets('con mostrarAcordes en false muestra solo la letra, sin acordes',
      (tester) async {
    const fuente = '''
{start_of_verse}
[G]Cuán grande [D]es tu amor
{end_of_verse}
''';
    final linea = ChordProParser.parse(fuente).secciones[0].lineas[0];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: LineaChordProWidget(linea: linea, mostrarAcordes: false),
        ),
      ),
    );

    expect(find.text('Cuán grande es tu amor'), findsOneWidget);
    expect(find.text('G'), findsNothing);
    expect(find.text('D'), findsNothing);
  });
}
