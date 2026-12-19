import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';
import 'package:app_alabanzas/screens/actividades/borrador_setlist.dart';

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
  test('Solo las filas con siguiente se pueden enganchar', () {
    final d = BorradorSetlist([a], [e, dos])
      ..enganchar('a', 0)
      ..enganchar('a', 1);
    expect(d.entradas.first.enganchadaConSiguiente, isTrue);
    expect(d.entradas.last.enganchadaConSiguiente, isFalse);
    d.enganchar('a', 0);
    expect(d.entradas.first.enganchadaConSiguiente, isFalse);
  });
}
