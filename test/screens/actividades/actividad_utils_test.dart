import 'package:app_alabanzas/screens/actividades/vista_rapida.dart';
import 'package:flutter/material.dart';
import 'package:app_alabanzas/core/formato_fecha.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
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

  test('Formato de 12 horas incluso al mediodía y medianoche', () {
    expect(formatearHora(DateTime(2026, 12, 19, 21, 7)), '9:07 PM');
    expect(formatearHora(DateTime(2026, 12, 20, 2)), '2:00 AM');
    expect(formatearHora(DateTime(2026)), '12:00 AM');
    expect(formatearHora(DateTime(2026, 1, 1, 12)), '12:00 PM');
  });
  test('Horas frecuentes sin duplicados, por frecuencia y luego cronológicas', () {
    expect(horasFrecuentes([]), contains(const TimeOfDay(hour: 19, minute: 30)));
    final lista = [
      for (final i in [1, 2, 3, 4, 5, 6, 6]) act.copyWith(fecha: DateTime(2026, 1, 1, i))
    ];
    expect(horasFrecuentes(lista).map((h) => h.hour), [1, 2, 3, 4, 6]);
  });
  test('Un medley cuenta una vez y tres minutos por cada parte', () {
    const tema = Cancion(
        id: '1',
        titulo: 'Medley',
        tonoOriginal: 'D',
        contenidoChordPro:
            '{part: Uno}\n{sov}\n{key: D}\n[D]Hola\n{eov}\n{part: Dos}\n{sov}\n{key: E}\n[E]Luz');
    final actividad = act
        .copyWith(fecha: DateTime(2026, 12, 19, 21, 7), setlist: [e, dos.copyWith(cantanteId: '')]);
    expect(minutosEstimados(actividad, {'1': ChordProParser.parse(tema.contenidoChordPro)}), 10);
    final texto = textoParaCompartir(actividad, {'1': tema}, {'m': 'David'});
    expect(texto, contains('Sábado 19 de diciembre · 9:07 PM'));
    expect(texto, contains('ADORACIÓN\n1. Medley — C (canta David)'));
    expect(texto, contains('· Uno (C) · Dos (D)'));
    expect(texto, isNot(contains('FINAL')));
  });

  test('Vista rápida ignora versos vacíos, reinicia por parte y conserva repeticiones', () {
    final tema = ChordProParser.parse('''{part: A}
{sov: Verso 4}
[G]Voz
{eov}
{part: B}
{sov: Intro}
{eov}
{sov: Verso 8}
{eov}
{sov: Verso 9}
[C]Primera
{eov}
{sov: Verso 10}
[D]Segunda
{eov}
{soc}
Voz
{eoc}
{soc}
Voz
{eoc}
{sov: Outro}
{eov}
{sov: Verso 13}
{eov}''');
    expect(estructura(tema, 'A'), 'Verso 1');
    expect(estructura(tema, 'B'), 'Intro · Verso 1 · Verso 2 · Coro ×2 · Outro');
  });
}
