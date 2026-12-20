import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/screens/contenido/editor_simple_screen.dart';
import 'package:app_alabanzas/screens/contenido/otro_acorde.dart';
import 'package:app_alabanzas/services/chordpro/pegar_cancion.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:app_alabanzas/widgets/linea_chordpro_widget.dart';

void main() {
  testWidgets('Pegar dos secciones propone y aplica el tono menor', (t) async {
    String? tono;
    final salida = await abrir(t, '', onTono: (v) => tono = v);
    await tocar(t, 'Pegar canción');
    await t.enterText(find.byType(TextField),
        'Coro\nAm   F\nVida plena\n\nVerso 1\n[C]Mi [G]voz\n[Am]');
    await t.pumpAndSettle();
    await tocar(t, 'Usar Am como tono');
    await tocar(t, 'Usar esta letra');
    await tocar(t, 'Listo');
    expect(tono, 'Am');
    expect(salida(), contains('[Am]Vida [F]plena'));
  });
  testWidgets('Mover el segundo acorde conserva el primero', (t) async {
    final salida = await abrir(t, '[G]maes[D/F#]tro');
    await tocar(t, 'Acordes');
    await tocar(t, 'maes');
    expect(find.text('G en «ma»'), findsOneWidget);
    await tocar(t, 'D/F# en «tro»');
    await tocar(t, 'Mover');
    await tocar(t, 's');
    await tocar(t, 'Listo');
    expect(salida(), '[G]mae[D/F#]stro');
  });
  test('Acordes arriba, etiquetas y directivas', () {
    final tema =
        pegarCancion('Coro\nAm   F\nVida plena\n\nVerso 1\n[C]Mi [G]voz\n[Am]');
    expect(tema.secciones.map((s) => s.etiqueta), ['Coro', 'Verso 1']);
    expect(
        tema.secciones.first.lineas.single.toChordPro(), '[Am]Vida [F]plena');
    expect(tema.secciones.last.lineas.last.esProgresion, isTrue);
    expect(
        pegarCancion('{start_of_chorus}\n[G]Luz\n{end_of_chorus}')
            .secciones
            .single
            .etiqueta,
        'Coro');
    expect(
        pegarCancion('Intro\n| Am F | G | x2')
            .secciones
            .single
            .lineas
            .single
            .toChordPro(),
        '| [Am] [F] | [G] | x2');
  });
  testWidgets('Otro acorde valida el bajo y muestra errores', (t) async {
    await t
        .pumpWidget(const MaterialApp(home: Scaffold(body: OtroAcorde('C'))));
    await t.enterText(find.byType(TextField), 'H7');
    await t.pumpAndSettle();
    expect(find.text('Revisa el acorde'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'D7/F#');
    await t.pumpAndSettle();
    expect(find.text('✓ válido'), findsOneWidget);
    expect(find.text('Usar D7/F#'), findsOneWidget);
  });
  testWidgets('Una palabra muy larga salta de fila sin desbordar', (t) async {
    final linea = ChordProParser.parseLinea('[Am]${"la" * 100}[D/F#]fin');
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 95, child: LineaChordProWidget(linea: linea)))));
    expect(t.takeException(), isNull);
    expect(t.getTopLeft(find.text('fin')).dy,
        greaterThan(t.getTopLeft(find.text('la' * 100)).dy));
  });
  for (final original in [
    '# nota\r\n{soc}\r\n[Sol]Voz  \r\n{eoc}\r\n',
    '{start_of_verse: Intro}\n| [Am] [F] | [G] | 2X\n{end_of_verse}\n\n',
    '[G]maes[D/F#]tro\nvida[G]'
  ]) {
    testWidgets('Abrir y guardar sin cambios $original', (t) async {
      final salida = await abrir(t, original);
      await tocar(t, 'Acordes');
      await tocar(t, 'Vista previa');
      await tocar(t, 'Guardar letra');
      expect(salida(), original);
    });
  }
  testWidgets('Lupa y acorde final', (t) async {
    final salida = await abrir(t, 'maestro');
    await tocar(t, 'Acordes');
    await tocar(t, 'maestro');
    await t.longPress(find.text('maestro'));
    await t.pumpAndSettle();
    await tocar(t, 't');
    await t.tap(find.byIcon(Icons.add).first);
    await t.pumpAndSettle();
    await tocar(t, 'Listo');
    expect(salida(), '[C]maes[C]tro[C]');
  });
  testWidgets('Compases y repeticiones', (t) async {
    final salida = await abrir(t, '');
    await tocar(t, 'Intro');
    await tocar(t, 'Sí');
    await tocar(t, 'Acordes');
    await t.tap(find.byIcon(Icons.add).first);
    await t.pumpAndSettle();
    await tocar(t, 'Dividir en 2');
    await tocar(t, '↻ ×1');
    await tocar(t, 'Vista previa');
    expect(find.text('×2'), findsOneWidget);
    await tocar(t, 'Listo');
    expect(salida(), contains('| [C] [C] | x2'));
  });
}

Future<void> tocar(WidgetTester t, String texto) async {
  final f = find.text(texto).first;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<String? Function()> abrir(WidgetTester t, String original,
    {ValueChanged<String>? onTono}) async {
  String? resultado;
  t.view.physicalSize = const Size(360, 720);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: Builder(
          builder: (context) => Scaffold(
              body: TextButton(
                  onPressed: () async {
                    resultado = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(
                            builder: (_) => MediaQuery(
                                data: const MediaQueryData(
                                    size: Size(360, 720),
                                    disableAnimations: true),
                                child: EditorSimpleScreen(
                                    onTono: onTono,
                                    contenidoInicial: original))));
                  },
                  child: const Text('Abrir'))))));
  await tocar(t, 'Abrir');
  return () => resultado;
}
