import 'package:app_alabanzas/screens/contenido/editor_simple_screen.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Crea, renombra y quita una parte sin perder la progresión ni el siguiente título',
      (t) async {
    t.view.physicalSize = const Size(900, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const fuente = '''{start_of_verse: Intro}
[Cm] ([Ab] [G]) x2
{end_of_verse}
{part: Segunda}
{start_of_chorus: Coro}
[G]Otra
{end_of_chorus}''';
    String? salida;
    await t.pumpWidget(MaterialApp(
        home: Builder(
            builder: (ctx) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      salida = await Navigator.push<String>(
                          ctx,
                          MaterialPageRoute(
                              builder: (_) => const EditorSimpleScreen(contenidoInicial: fuente)));
                    },
                    child: const Text('Abrir'))))));
    Future<void> tocar(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> guardar(String valor) async {
      await t.enterText(
          find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
          valor);
      await t.pump();
      await tocar(find.text('Guardar'));
    }

    await tocar(find.text('Abrir'));
    Future<void> crear() async {
      await tocar(find.byIcon(Icons.more_vert).first);
      await tocar(find.text('Empieza una nueva canción del medley…'));
      await guardar('Primera');
    }

    await crear();
    await tocar(find.byTooltip('Quitar título').first);
    expect(find.text('Primera'), findsNothing);
    await crear();
    await tocar(find.byTooltip('Editar título').first);
    await guardar('Apertura');
    await tocar(find.text('Listo'));
    final tema = ChordProParser.parse(salida!);
    expect(tema.partes, ['Apertura', 'Segunda']);
    expect(tema.secciones.first.etiqueta, 'Intro');
    expect(tema.secciones.first.lineas.single.toChordPro(), '[Cm] ([Ab] [G]) x2');
  });
}
