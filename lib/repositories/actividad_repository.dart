import 'package:flutter/foundation.dart';

import '../models/estado_en_vivo_local.dart';
import 'package:app_alabanzas/core/firestore/equipo_collections.dart';
import 'package:app_alabanzas/core/firestore/firestore_repository.dart';
import 'package:app_alabanzas/models/actividad.dart';

/// Acceso a la subcolección `equipos/{equipoId}/actividades`.
class ActividadRepository extends FirestoreRepository<Actividad> {
  ActividadRepository({required String equipoId})
      : super(
          coleccionDeEquipo(equipoId, 'actividades').withConverter<Actividad>(
            fromFirestore: Actividad.converter.fromFirestore,
            toFirestore: Actividad.converter.toFirestore,
          ),
        );

  /// Para el calendario de actividades (Paso 6): más reciente primero.
  Stream<List<Actividad>> watchOrdenadasPorFecha() {
    return collection
        .orderBy('fecha', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  /// La comprobación y el borrado comparten transacción para que otro
  /// integrante no pueda iniciar el servicio entre ambos pasos.
  Future<Actividad?> eliminarSiInactiva(String id) async {
    final ref = collection.doc(id);
    return collection.firestore.runTransaction<Actividad?>((tx) async {
      final actual = (await tx.get(ref)).data();
      if (actual == null) throw StateError('La actividad ya no existe');
      if (actual.enVivo) return null;
      tx.delete(ref);
      return actual;
    });
  }

  /// Al editar el programa no se modifica el estado de la transmisión.
  Future<void> guardarPrograma(Actividad actividad) {
    final datos = actividad.toMap()
      ..remove('estadoEnVivo')
      ..remove('pasoActivoIndice')
      ..remove('vueltaExtra')
      ..remove('cancionActivaId')
      ..remove('seccionActivaIndice');
    return collection.doc(actividad.id).update(datos);
  }

  /// Evita reemplazar cambios simultáneos de otro miembro al asignar o deshacer.
  Future<void> cambiarEntradas(Actividad antes, Actividad despues) {
    final ref = collection.doc(antes.id);
    return collection.firestore.runTransaction<void>((tx) async {
      final actual = (await tx.get(ref)).data();
      if (actual == null ||
          !listEquals(actual.bloquesOrdenados, antes.bloquesOrdenados) ||
          !listEquals(actual.entradasOrdenadas, antes.entradasOrdenadas)) {
        throw StateError('El setlist cambió');
      }
      final mapa = despues.toMap();
      tx.update(ref, {'bloques': mapa['bloques'], 'setlist': mapa['setlist']});
    });
  }

  /// Cambia solo la posición, sin sobrescribir ediciones del setlist.
  Future<void> transmitir(EstadoEnVivoLocal e) => collection.doc(e.actividadId).update({
        'estadoEnVivo': e.toJson(),
        'pasoActivoIndice': e.pasoActivoIndice,
        'vueltaExtra': e.vueltaExtra,
        'cancionActivaId': e.cancionActivaId,
        'seccionActivaIndice': e.seccionActivaIndice,
      });
}
