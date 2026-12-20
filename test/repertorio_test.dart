import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/repositories/favorita_repository.dart';
import 'package:app_alabanzas/screens/contenido/repertorio_screen.dart';
import 'package:app_alabanzas/screens/contenido/agregar_alabanza_screen.dart';
import 'package:app_alabanzas/screens/contenido/editor_simple_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Datos<T> extends Fake implements Repositorio<T> {
  _Datos(this.lista);
  final List<T> lista;
  @override
  Stream<List<T>> watchAll() => Stream.value(lista);
  @override
  Future<List<T>> fetchAll() async => lista;
}

class _Favoritas extends Fake implements FavoritaRepository {
  @override
  Stream<Set<String>> watchIds() => Stream.value(<String>{});
}

class _Sesion extends Fake implements AutenticacionService {
  @override
  Null get usuarioActual => null;
}

void main() {
  for (final mover in [false, true]) {
    testWidgets('Cambio de tono en el editor, transponer $mover',
        (tester) async {
      String? resultado, tono;
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async {
                        resultado = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                                builder: (_) => EditorSimpleScreen(
                                    onTono: (t) => tono = t,
                                    contenidoInicial:
                                        '{start_of_verse: Verso 1}\n[C]Una [Am]gran [F/A]voz\n{end_of_verse}\n{part: Segunda}\n{start_of_chorus: Coro}\n{key: G}\n[G]Luz\n[C] ([Am] [F/A]) x2\n{end_of_chorus}')));
                      },
                      child: const Text('Abrir'))))));
      Future<void> tocar(String texto) async {
        await tester.tap(find.text(texto).last);
        await tester.pumpAndSettle();
      }

      await tocar('Abrir');
      await tocar('Acordes');
      await tocar('Una');
      await tocar('Tono C');
      await tocar('D');
      await tocar('Usar D');
      await tocar(mover ? 'Transponer los acordes' : 'Solo corregir el tono');
      await tocar('Vista previa');
      expect(find.text('Segunda'), findsOneWidget);
      await tocar('Listo');
      expect(tono, 'D');
      expect(resultado, contains('{part: Segunda}'));
      expect(resultado,
          contains(mover ? '[D] ([Bm] [G/B]) x2' : '[C] ([Am] [F/A]) x2'));
      expect(
          resultado,
          contains(
              mover ? '[D]Una [Bm]gran [G/B]voz' : '[C]Una [Am]gran [F/A]voz'));
      expect(resultado, contains(mover ? '{key: A}' : '{key: G}'));
    });
  }
  for (final oscuro in [false, true]) {
    testWidgets('Repertorio, alta y avance a 360 px, oscuro $oscuro',
        (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final tema = oscuro ? AppTheme.dark : AppTheme.light;
      await tester.pumpWidget(MultiProvider(providers: [
        Provider<AutenticacionService>.value(value: _Sesion()),
        Provider<FavoritaRepository>.value(value: _Favoritas()),
        ChangeNotifierProvider.value(value: await PreferenciasService.cargar()),
        Provider<Repositorio<Ritmo>>.value(
            value: _Datos(const [Ritmo(id: 'a', nombre: 'Rock')])),
        Provider<Repositorio<Artista>>.value(value: _Datos<Artista>([])),
        Provider<Repositorio<Cancion>>.value(
            value: _Datos(const [
          Cancion(
              id: '1',
              titulo: 'Luz',
              tonoOriginal: 'C',
              contenidoChordPro: 'Luz',
              ritmoId: 'a'),
          Cancion(
              id: '2',
              titulo: 'Voz',
              tonoOriginal: 'D',
              contenidoChordPro: 'Voz')
        ]))
      ], child: MaterialApp(theme: tema, home: const RepertorioScreen())));
      await tester.pumpAndSettle();
      Future<void> tocar(String t) async {
        await tester.ensureVisible(find.text(t).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(t).first);
        await tester.pumpAndSettle();
      }

      expect(find.text('Todas · 2'), findsOneWidget);
      expect(find.text('Voz'), findsOneWidget);
      await tocar('Rock');
      expect(find.text('Luz'), findsOneWidget);
      expect(find.text('Voz'), findsNothing);
      await tocar('Todas · 2');
      await tester.enterText(find.byType(TextField), 'voz');
      await tester.pumpAndSettle();
      expect(find.text('Luz'), findsNothing);
      await tocar('Agregar');
      expect(find.byType(AgregarAlabanzaScreen), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -520));
      await tester.pumpAndSettle();
      await tocar('Escribir letra y acordes');
      expect(find.byType(EditorSimpleScreen), findsOneWidget);
      await tester.tap(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'Una voz');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tocar('Acordes');
      await tocar('Una');
      await tocar('Siguiente →');
      expect(find.textContaining('Acorde para «voz»'), findsOneWidget);
      await tocar('Dm');
      expect(find.text('Otro…'), findsOneWidget);
      await tocar('Vista previa');
      await tocar('Listo');
      expect(find.text('Editar letra y acordes'), findsOneWidget);
    });
  }
}
