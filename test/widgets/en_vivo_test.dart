import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/nota.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/models/estado_en_vivo_local.dart';
import 'package:app_alabanzas/screens/en_vivo/en_vivo_screen.dart';
import 'package:app_alabanzas/screens/en_vivo/vista_en_vivo_screen.dart';
import 'package:app_alabanzas/services/en_vivo/sesion_en_vivo.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/widgets/linea_chordpro_widget.dart';

void main() {
  final actividad = Actividad(id: 'a', nombre: 'Domingo', fecha: DateTime(2026), setlist: const [
    SetlistEntry(cancionId: '1', orden: 0, cantanteId: 'yo', enganchadaConSiguiente: true),
    SetlistEntry(cancionId: '2', orden: 1, cantanteId: 'yo')
  ]);
  const canciones = [
    Cancion(
        id: '1',
        titulo: 'Medley',
        tonoOriginal: 'G',
        bpm: 90,
        contenidoChordPro:
            '{part: Inicio}\n{soc}\n[G]Voz\n{eoc}\n{soc}\n[G]Voz\n{eoc}\n{part: Segunda}\n{sov}\n{key: Cm}\n[Cm]Luz\n{eov}'),
    Cancion(id: '2', titulo: 'Final', tonoOriginal: 'F', contenidoChordPro: '{sov}\n[F]Sol\n{eov}')
  ];
  EstadoEnVivoLocal evento(int secuencia, int indice) => EstadoEnVivoLocal(
      actividadId: 'a',
      sesionId: 's',
      pasoActivoIndice: indice,
      secuencia: secuencia,
      cancionActivaId: indice == 3 ? '2' : '1');
  final nube = <EstadoEnVivoLocal>[], local = <EstadoEnVivoLocal>[];
  SesionEnVivo crear(RolMiembro rol) {
    nube.clear();
    local.clear();
    return SesionEnVivo(
        yo: Miembro(id: 'yo', nombre: 'Ana', uid: 'u', roles: [rol]),
        publicarNube: (e) async {
          nube.add(e);
        },
        publicarLocal: (e) async {
          local.add(e);
        })
      ..actualizarActividades([actividad])
      ..actualizarCanciones(canciones)
      ..actualizarNotas(const [
        Nota(
            id: 'n',
            texto: 'Suave',
            autorUid: 'u',
            compartida: true,
            cancionId: '1',
            seccionEtiqueta: 'Coro')
      ]);
  }

  test('Alterna Nearby y Firestore sin retroceder y acepta detener', () {
    final s = crear(RolMiembro.musico);
    s.recibir(evento(3, 2));
    s.actualizarActividades([actividad.copyWith(estadoEnVivo: evento(2, 1))]);
    expect(s.indice, 2);
    s.actualizarActividades([actividad.copyWith(estadoEnVivo: evento(4, 3))]);
    s.recibir(evento(3, 1));
    expect(s.indice, 3);
    s.recibir(EstadoEnVivoLocal(
        actividadId: 'a', sesionId: 's', secuencia: 5, tipoEvento: TipoEventoEnVivo.detener));
    expect(s.activa, isFalse);
    s.dispose();
  });
  Future<SesionEnVivo> montar(WidgetTester t, RolMiembro rol,
      {bool recordar = true,
      bool iniciar = true,
      AccesoServicio acceso = AccesoServicio.normal}) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferenciasService.cargar();
    await prefs.cambiarMantenerPantallaEncendida(false);
    final s = crear(rol);
    if (!s.dirige) s.recibir(evento(1, 0));
    if (recordar) await prefs.recordarSesion('u', 's');
    await t.pumpWidget(ChangeNotifierProvider.value(
        value: prefs,
        child: MaterialApp(
            builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: const TextScaler.linear(1.3), disableAnimations: true),
                child: child!),
            home: Scaffold(
                body: EntradaServicio(
                    acceso: acceso, sesion: s, ritmos: const [], pedirPermisos: () {})))));
    await t.pumpAndSettle();
    if (s.dirige && iniciar && acceso != AccesoServicio.iniciar) {
      await t.tap(find.text('Iniciar y dirigir'));
      await t.pumpAndSettle();
    }
    return s;
  }

  testWidgets('Entrada muestra el estado correcto según el rol', (t) async {
    await montar(t, RolMiembro.lider, iniciar: false);
    expect(find.text('Iniciar y dirigir'), findsOneWidget);
    expect(find.text('Todos los que estén cerca entran contigo'), findsOneWidget);
  });

  testWidgets('Setlists inicia una sola sesión y publica por ambas vías', (t) async {
    final s = await montar(t, RolMiembro.lider, recordar: false, acceso: AccesoServicio.iniciar);
    expect(find.byType(VistaEnVivoScreen), findsOneWidget);
    expect(nube.single.actividadId, actividad.id);
    expect(local.single, nube.single);
    s.detener();
    await t.pumpAndSettle();
    expect(s.activa, isFalse);
    expect(find.byType(VistaEnVivoScreen), findsNothing);
  });
  testWidgets('Setlists permite seguir sin publicar ni requerir un ingreso anterior', (t) async {
    await montar(t, RolMiembro.cantante, recordar: false, acceso: AccesoServicio.seguir);
    expect(find.byType(VistaEnVivoScreen), findsOneWidget);
    expect(nube, isEmpty);
    expect(local, isEmpty);
  });
  for (final rol in [RolMiembro.cantante, RolMiembro.musico]) {
    testWidgets('Reingreso de ${rol.name} sin selector y sin deslizamiento', (t) async {
      final s = await montar(t, rol);
      expect(find.byType(VistaEnVivoScreen), findsOneWidget);
      expect(find.text('TE TOCA'), findsOneWidget); // Ambas entradas cantan 'yo'.
      if (rol == RolMiembro.cantante) {
        expect(find.text('Voz'), findsNWidgets(2)); // Letra y anticipo del coro repetido.
        expect(find.text('SIGUE · CORO'), findsOneWidget);
        expect(find.text('Ver acordes'), findsNothing);
        expect(find.byType(LineaChordProWidget), findsNothing);
      } else {
        expect(find.byType(LineaChordProWidget), findsWidgets);
        expect(find.text('Ver solo letra'), findsOneWidget);
      }
      await t.drag(find.byType(PageView), const Offset(-300, 0));
      await t.pumpAndSettle();
      expect(s.indice, 0);
      expect(t.widget<PageView>(find.byType(PageView)).controller!.page, 0);
      expect(find.textContaining('DESPUÉS DE ESTE'), findsNothing);
      s.recibir(evento(2, 1));
      await t.pumpAndSettle();
      expect(find.textContaining('cambia a Cm'), findsOneWidget);
      s.recibir(evento(3, 2));
      await t.pumpAndSettle();
      expect(find.textContaining('sin pausa'), findsWidgets);
      s.recibir(
          EstadoEnVivoLocal(actividadId: 'a', versionContrato: 3, sesionId: 's', secuencia: 4));
      await t.pumpAndSettle();
      expect(find.text(avisoVersion), findsOneWidget);
    });
  }
  testWidgets('Primera entrada del músico y salida al detener', (t) async {
    final s = await montar(t, RolMiembro.musico, recordar: false);
    expect(find.text('Orden del servicio'), findsOneWidget);
    expect(find.text('Setlist'), findsOneWidget);
    expect(find.text('2 alabanzas'), findsOneWidget);
    expect(find.text('Medley'), findsOneWidget);
    expect(find.text('Final'), findsOneWidget);
    expect(find.text('Canta: tú'), findsNWidgets(2));
    expect(find.text('sin pausa'), findsOneWidget);
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.byType(VistaEnVivoScreen), findsOneWidget);
    s.recibir(EstadoEnVivoLocal(
        actividadId: 'a', sesionId: 's', secuencia: 2, tipoEvento: TipoEventoEnVivo.detener));
    await t.pumpAndSettle();
    expect(find.byType(VistaEnVivoScreen), findsNothing);
  });
  testWidgets('El líder repite y salta al primer paso del nodo por ambas vías', (t) async {
    final s = await montar(t, RolMiembro.lider);
    await t.tap(find.text('Repetir Coro'));
    await t.pumpAndSettle();
    expect(s.extra, 1);
    expect(nube.last.vueltaExtra, 1);
    expect(local, nube);
    expect(find.textContaining('otra vez'), findsOneWidget);
    await t.tap(find.text('Ir a…'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('2 · Segunda').last);
    await t.pumpAndSettle();
    expect(s.indice, 2);
    expect(s.extra, 0);
    expect(nube.last.seccionActivaIndice, 2);
    expect(local, nube);
    expect(nube.last.secuencia, 3);
    await t.drag(find.byType(PageView), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(s.indice, 3);
    expect(nube.last.cancionActivaId, '2');
  });
  test('El líder avanza si falla una vía y conserva la vista si fallan ambas', () async {
    var fallaLocal = false;
    final s = SesionEnVivo(
        yo: const Miembro(id: 'l', nombre: 'Ana', roles: [RolMiembro.lider]),
        publicarNube: (e) async => throw StateError('sin internet'),
        publicarLocal: (e) async {
          if (fallaLocal) throw StateError('sin red local');
        })
      ..actualizarActividades([actividad])
      ..actualizarCanciones(canciones)
      ..red(pares: 1)
      ..iniciar();
    await Future<void>.delayed(Duration.zero);
    expect(s.sinConexion, isFalse);
    fallaLocal = true;
    s.ir(1);
    await Future<void>.delayed(Duration.zero);
    expect(s.sinConexion, isTrue);
    expect(s.indice, 1);
    fallaLocal = false;
    s.repetir();
    await Future<void>.delayed(Duration.zero);
    expect(s.sinConexion, isFalse);
    expect(s.extra, 1);
    s.detener();
    expect(s.estado!.tipoEvento, TipoEventoEnVivo.detener);
    expect(s.estado!.pasoActivoIndice, isNull);
    expect(s.estado!.cancionActivaId, isNull);
    s.dispose();
  });
  test('Un seguidor no puede iniciar, cambiar de paso, repetir ni detener', () {
    final s = crear(RolMiembro.musico)..iniciar();
    expect(s.activa, isFalse);
    s
      ..recibir(evento(1, 0))
      ..ir(2)
      ..repetir()
      ..detener();
    expect(s.indice, 0);
    expect(s.extra, 0);
    expect(s.activa, isTrue);
    expect(local, isEmpty);
    expect(nube, isEmpty);
    s.dispose();
  });
  testWidgets('El músico alterna su vista, consulta notas y ajusta la letra sin transmitir',
      (t) async {
    final s = await montar(t, RolMiembro.musico);
    await t.tap(find.text('Ver solo letra'));
    await t.pumpAndSettle();
    expect(find.byType(LineaChordProWidget), findsNothing);
    await t.tap(find.text('Ver acordes'));
    await t.pumpAndSettle();
    expect(find.byType(LineaChordProWidget), findsWidgets);
    await t.ensureVisible(find.text('NOTAS DEL EQUIPO'));
    await t.pumpAndSettle();
    await t.tap(find.text('NOTAS DEL EQUIPO'));
    await t.pumpAndSettle();
    expect(find.textContaining('Suave'), findsOneWidget);
    await t.tap(find.byTooltip('Tamaño de letra'));
    await t.pumpAndSettle();
    await t.tap(find.text('Grande'));
    await t.pumpAndSettle();
    expect(t.widget<LineaChordProWidget>(find.byType(LineaChordProWidget).first).escala,
        greaterThan(1));
    expect(s.indice, 0);
    expect(local, isEmpty);
    expect(nube, isEmpty);
  });
}
