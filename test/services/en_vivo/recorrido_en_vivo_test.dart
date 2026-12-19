import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:app_alabanzas/services/en_vivo/recorrido_en_vivo.dart';
import 'package:app_alabanzas/services/sync_local/conexion_local_service.dart';

void main() {
  const a = SetlistEntry(
      cancionId: 'a',
      bloqueId: 'a',
      orden: 0,
      cantanteId: 'yo',
      tonoAsignado: 1,
      enganchadaConSiguiente: true);
  const b = SetlistEntry(cancionId: 'b', bloqueId: 'b', orden: 0, cantanteId: 'tu');
  final actividad = Actividad(id: 'x', nombre: 'Culto', fecha: DateTime(2026), setlist: const [
    b,
    a
  ], bloques: const [
    BloqueSetlist(id: 'b', nombre: 'Final', orden: 2),
    BloqueSetlist(id: 'v', nombre: 'Vacío', orden: 1),
    BloqueSetlist(id: 'a', nombre: 'Cumbias', orden: 0)
  ]);
  const coro = '{soc}\n[C]Luz\n{eoc}\n';
  final temas = {
    'a': ChordProParser.parse('{sov}\n{eov}\n$coro$coro{sov}\nVoz\n{eov}\n$coro'),
    'b': ChordProParser.parse(coro)
  };
  final pasos = recorridoDe(actividad, temas);
  test('Orden de bloques sin vacíos, conservando los índices originales', () {
    expect(pasos.map((p) => p.bloqueId), ['a', 'a', 'a', 'a', 'b']);
    expect(pasos.first.seccionIndice, 1);
    expect(siguiente(pasos, 4), isNull);
  });
  test('Coro doble y repetición no consecutiva', () {
    expect(pasos.map((p) => p.vuelta), [1, 2, 1, 1, 1]);
    expect(pasos[1].vueltasTotales, 2);
    expect(pasos[3].vueltasTotales, 1);
    expect(cambioAlTerminar(pasos, 0), isNull);
  });
  final medley = recorridoDe(actividad, {
    'a': ChordProParser.parse(
        '{part: Uno}\n{soc}\n{key: G#}\nVoz\n{eoc}\n{part: Dos}\n{soc}\n{key: Cm}\nSol\n{eoc}\n{part: Tres}\n$coro')
  });
  test('Tres partes del medley', () {
    expect(medley.map((p) => p.parteIndice), [0, 1, 2]);
    expect(rutaDe(medley[1]), contains('2 · Dos'));
  });
  test('Aviso de cambio transportado', () {
    expect(medley.first.tono, 'A');
    expect(cambioAlTerminar(medley, 0)!.tono, 'C#m');
  });
  test('Enganche solo al cerrar la entrada', () {
    expect(pasos.where((p) => p.enganchadoConSiguiente).single, pasos[3]);
    expect(cambioAlTerminar(pasos, 3)!.sinPausa, isTrue);
  });
  test('La misma canción admite dos tonos en el servicio', () {
    final lista = recorridoDe(actividad.copyWith(setlist: [a, b.copyWith(cancionId: 'a')]), temas);
    expect(lista.first.seccion.lineas.first.toChordPro(), '[C#]Luz');
    expect(lista.last.seccion.lineas.first.toChordPro(), '[C]Luz');
  });
  test('Contrato v2, sobre nativo y Firestore', () {
    final e = EstadoEnVivoLocal(
        actividadId: 'x',
        sesionId: 's',
        secuencia: 8,
        pasoActivoIndice: 3,
        vueltaExtra: 2,
        cancionActivaId: 'a',
        seccionActivaIndice: 4);
    final recibido = ConexionLocalService.decodificar({'message': jsonEncode(e.toJson())});
    expect(recibido, e);
    expect(recibido.versionContrato, 2);
    expect(indiceRecibido(pasos, recibido), 3);
    final doc = actividad.copyWith(estadoEnVivo: e, pasoActivoIndice: 3, vueltaExtra: 2);
    expect(Actividad.fromMap('x', doc.toMap()).estadoEnVivo, e);
  });
  test('Se sigue a v1 por sección y se rechazan versiones futuras', () {
    final e = EstadoEnVivoLocal.fromJson(
        const {'actividadId': 'x', 'cancionActivaId': 'a', 'seccionActivaIndice': 2});
    expect(e.versionContrato, 1);
    expect(indiceRecibido(pasos, e), 1);
    expect(
        indiceRecibido(
            pasos, EstadoEnVivoLocal(actividadId: 'x', versionContrato: 3, pasoActivoIndice: 1)),
        -1);
  });
}
