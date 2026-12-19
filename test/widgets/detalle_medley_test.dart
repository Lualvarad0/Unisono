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

void main() {
  testWidgets('El mapa lleva a una parte lejana y omite comentarios y guiones', (t) async {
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
    await t.pumpWidget(MultiProvider(providers: [
      Provider<Repositorio<Cancion>>.value(value: _Repo([cancion])),
      Provider<Repositorio<Ritmo>>.value(value: _Repo<Ritmo>([])),
      Provider<Repositorio<Artista>>.value(value: _Repo<Artista>([])),
      Provider<NotaRepository>.value(value: _Notas()),
      Provider<FavoritaRepository>.value(value: _Favoritas()),
      ChangeNotifierProvider<PreferenciasService>(create: (_) => _Preferencias()),
    ], child: const MaterialApp(home: DetalleAlabanzaScreen(cancionId: '1'))));
    await t.pumpAndSettle();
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
  });
}
