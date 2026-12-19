import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/nota.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/repositories/favorita_repository.dart';
import 'package:app_alabanzas/repositories/nota_repository.dart';
import 'package:app_alabanzas/screens/contenido/detalle_alabanza_screen.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';

class _Repo<T> extends Fake implements Repositorio<T> {
  _Repo(this.datos);
  final List<T> datos;
  @override
  Stream<List<T>> watchAll() => Stream.value(datos);
}

class _Notas extends _Repo<Nota> implements NotaRepository {
  _Notas() : super([]);
}

class _Favoritas extends Fake implements FavoritaRepository {
  @override
  Stream<Set<String>> watchIds() => Stream.value({});
}

class _Preferencias extends ChangeNotifier implements PreferenciasService {
  @override
  double get escalaTextoCancion => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> montar(WidgetTester t, Cancion cancion, {bool oscuro = false}) async {
  await t.pumpWidget(MultiProvider(
      providers: [
        Provider<Repositorio<Cancion>>.value(value: _Repo([cancion])),
        Provider<Repositorio<Ritmo>>.value(value: _Repo<Ritmo>([])),
        Provider<Repositorio<Artista>>.value(value: _Repo<Artista>([])),
        Provider<NotaRepository>.value(value: _Notas()),
        Provider<FavoritaRepository>.value(value: _Favoritas()),
        ChangeNotifierProvider<PreferenciasService>(create: (_) => _Preferencias()),
      ],
      child: MaterialApp(
          theme: oscuro ? ThemeData.dark() : ThemeData.light(),
          home: const DetalleAlabanzaScreen(cancionId: '1'))));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Cinco pestañas, auto-scroll y salto al último bloque en oscuro', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final texto =
        [for (var i = 1; i <= 5; i++) '{part: Tema $i}\n{soc}\n[C]Canto $i\n{eoc}'].join('\n');
    await montar(t, Cancion(id: '1', titulo: 'Medley', tonoOriginal: 'C', contenidoChordPro: texto),
        oscuro: true);
    expect(find.text('CANCIÓN 5 DE 5'), findsOneWidget);
    expect(find.text('En 1:'), findsOneWidget);
    await t.tap(find.byTooltip('Iniciar auto-scroll'));
    // Esperar a que terminen todas las animaciones llevaría el auto-scroll hasta el final.
    await t.pump();
    for (var segundo = 0; segundo < 25 && find.text('En 2:').evaluate().isEmpty; segundo++) {
      await t.pump(const Duration(seconds: 1));
      await t.pump();
    }
    await t.pump();
    expect(find.text('En 2:'), findsOneWidget);
    await t.tap(find.byTooltip('Detener auto-scroll'));
    await t.pumpAndSettle();
    await t.drag(find.text('Tema 2').first, const Offset(-360, 0));
    await t.pumpAndSettle();
    await t.tap(find.text('Tema 5').first);
    await t.pumpAndSettle();
    expect(find.text('En 5:'), findsOneWidget);
    expect(find.text('Tema 5').last.hitTestable(), findsOneWidget);
  });
  testWidgets('Una canción normal mantiene su mapa y tono original', (t) async {
    await montar(
        t,
        const Cancion(
            id: '1',
            titulo: 'Una canción',
            tonoOriginal: 'C',
            contenidoChordPro: '{soc}\n[C]Voz\n{eoc}'));
    expect(find.text('Tono'), findsOneWidget);
    expect(find.text('Coro'), findsOneWidget);
    expect(find.text('CORO'), findsOneWidget);
    expect(find.text('Tono del medley'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
  testWidgets('El mapa lleva a una parte lejana y omite comentarios y guiones', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final letra = List.filled(32, 'Una línea').join('\n');
    final cancion =
        Cancion(id: '1', titulo: 'Bueno es Dios medley', tonoOriginal: 'C', contenidoChordPro: '''
{sov: Verso 7}
------------Grita, Canta, Danza------------
{eov}
{sov: Intro}
[C] ([G] [Am]) x2
{eov}
{sov: Verso 8}
$letra
{eov}
{sov: Verso 9}
{comment: indicación}
{eov}
---Yo tengo gozo, tengo alegría---
{soc}
{key: G}
$letra
{eoc}''');
    await montar(t, cancion);
    expect(find.text('Medley · 2 canciones'), findsOneWidget);
    expect(find.textContaining('---'), findsNothing);
    expect(find.text('Verso 9'), findsNothing);
    expect(find.text('Verso 7'), findsNothing);
    expect(find.text(') x2'), findsOneWidget);
    final segunda = find.text('Yo tengo gozo, tengo alegría');
    expect(segunda, findsNWidgets(2));
    expect(t.getBottomLeft(segunda.last).dy, greaterThan(600));
    await t.tap(segunda.first);
    await t.pumpAndSettle();
    expect(t.getBottomLeft(segunda.last).dy, lessThan(600));
    expect(t.getTopLeft(segunda.last).dy, greaterThan(64));
    expect(find.text('En 2:'), findsOneWidget);
    expect(find.text('Coro'), findsOneWidget);
    expect(t.getTopLeft(segunda.last).dy, greaterThan(t.getBottomLeft(find.text('En 2:')).dy));
    await t.tap(segunda.last);
    await t.pumpAndSettle();
    expect(find.text('CORO'), findsNothing);
    await t.tap(find.text('Coro'));
    await t.pumpAndSettle();
    expect(find.text('CORO'), findsOneWidget);
    await t.tap(find.text('Grita, Canta, Danza').first);
    await t.pumpAndSettle();
    expect(find.text('En 1:'), findsOneWidget);
    await t.tap(find.text('Verso 1'));
    await t.pumpAndSettle();
    expect(
        t.getTopLeft(find.text('VERSO 1')).dy, greaterThan(t.getBottomLeft(find.text('En 1:')).dy));
    final scroll = t.widget<CustomScrollView>(find.byType(CustomScrollView)).controller!;
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await t.pumpAndSettle();
    expect(find.text('En 2:'), findsOneWidget);
    scroll.jumpTo(0);
    await t.pumpAndSettle();
    expect(find.text('Tono del medley'), findsOneWidget);
    expect(find.text('±0'), findsOneWidget);
    await t.tap(find.byTooltip('Subir medio tono'));
    await t.pumpAndSettle();
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('2 · G#'), findsOneWidget);
  });
}
