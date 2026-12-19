import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';
import 'package:app_alabanzas/screens/actividades/borrador_setlist.dart';
import 'package:app_alabanzas/screens/actividades/editor_bloques.dart';

void main() {
  const a = BloqueSetlist(id: 'a', nombre: 'Adoración', orden: 0, ritmoIds: ['r']);
  const b = BloqueSetlist(id: 'b', nombre: 'Final', orden: 1);
  const c = Cancion(
      id: '1',
      titulo: 'Una canción de título largo',
      tonoOriginal: 'D',
      contenidoChordPro: '',
      ritmoId: 'r');
  const e =
      SetlistEntry(cancionId: '1', cantanteId: 'm', orden: 0, bloqueId: 'a', tonoAsignado: -2);
  final dos = e.copyWith(cancionId: '2', orden: 1);
  final hoy = DateTime(2026, 12, 31, 23);
  final act = Actividad(
      id: 'x',
      nombre: 'Culto',
      fecha: hoy,
      bloques: const [b, a],
      setlist: [e.copyWith(bloqueId: 'b', cancionId: '3'), dos, e]);
  test('Actividad anterior conserva el orden y escribe el bloque al guardar', () {
    final vieja = Actividad.fromMap('v', const {
      'setlist': [
        {'cancionId': '2', 'orden': 1},
        {'cancionId': '1', 'orden': 0}
      ]
    });
    expect(vieja.bloques.single.nombre, 'Setlist');
    expect(vieja.setlist.map((x) => x.cancionId), ['1', '2']);
    expect(vieja.setlist.first.enganchadaConSiguiente, isFalse);
    expect(Actividad.fromMap('v', vieja.toMap()), vieja);
  });
  test('Orden del servicio y sugerencia por género', () {
    expect(ordenPlano(act).map((x) => x.cancionId), ['1', '2', '3']);
    expect(bloqueSugerido(c, [b, a]), 'a');
    expect(bloqueSugerido(c, [b]), isNull);
    expect(bloquesIniciales([]).map((x) => x.id).toSet(), hasLength(4));
  });
  test('Historial por cantante y días civiles', () {
    final lista = [
      act.copyWith(fecha: DateTime(2026), setlist: [e.copyWith(tonoAsignado: 4)]),
      act
    ];
    expect(ultimoTonoDe(cancionId: '1', cantanteId: 'm', anteriores: lista), -2);
    expect(ultimoTonoDe(cancionId: '1', cantanteId: 'otro', anteriores: lista), isNull);
    expect(diasDesdeUltimoUso('1', lista, hoy: DateTime(2027)), 1);
    expect(diasDesdeUltimoUso('9', lista), isNull);
    expect([
      for (final i in [-1, 0, 1, 6, 7]) etiquetaRelativa(DateTime(2026, 12, 31 + i), hoy)
    ], [
      '',
      'Hoy',
      'Mañana',
      'En 6 días',
      ''
    ]);
  });
  test('Mover rompe ambos enlaces y la copia conserva el original', () {
    final d = BorradorSetlist([a, b], [e, dos, e.copyWith(orden: 2, cancionId: '3')])
      ..enganchar('a', 0)
      ..enganchar('a', 1);
    final copia = d.copia();
    expect(copia.mover('a', 1, destino: 'b'), ['1', '3']);
    expect(copia.entradas.any((x) => x.enganchadaConSiguiente), isFalse);
    expect(copia.entradas.last.orden, 0);
    expect(d.entradas.first.enganchadaConSiguiente, isTrue);
    expect(d.mover('a', 1), ['1', '3']);
  });
  test('Insertar entre enganchadas y aplicar plantilla conserva canciones', () {
    final d = BorradorSetlist.desde(act)..enganchar('a', 0);
    expect(d.mover('b', 0, destino: 'a', posicion: 1), ['2']);
    d.aplicar(const PlantillaSetlist(id: 'p', nombre: 'Domingo', bloques: [a, b]));
    expect(d.entradas.map((x) => x.cancionId), ['1', '3', '2']);
    expect(d.bloques.last.id, isNot('b'));
  });
  test('La plantilla ordena los bloques coincidentes sin perder sus filas', () {
    final d = BorradorSetlist.desde(act);
    d.aplicar(PlantillaSetlist(
        id: 'p', nombre: 'Otro orden', bloques: [b.copyWith(orden: 0), a.copyWith(orden: 1)]));
    expect(d.entradas.map((x) => x.cancionId), ['3', '1', '2']);
  });
  for (final modo in Brightness.values) {
    testWidgets('Editor estrecho y enganches en $modo', (t) async {
      final d = BorradorSetlist([a, b], [e, dos]);
      await t.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: modo),
          home: Scaffold(
              body: SizedBox(
                  width: 328,
                  child: SingleChildScrollView(
                      child: StatefulBuilder(
                          builder: (_, actualizar) => EditorBloques(
                              datos: d,
                              ritmos: const [],
                              canciones: const [c],
                              miembros: const [],
                              agregar: (_) {},
                              cambiar: () => actualizar(() {}))))))));
      await t.tap(find.text('Enganchar con la siguiente'));
      await t.pumpAndSettle();
      expect(find.text('Enganchadas · sin pausa'), findsOneWidget);
      expect(d.entradas.first.enganchadaConSiguiente, isTrue);
    });
  }
}
