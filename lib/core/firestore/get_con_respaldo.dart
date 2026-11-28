import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Cuánto esperar al servidor antes de resolver con lo que haya en la
/// caché local — ver [consultarConRespaldo] y [leerConRespaldo].
const _esperaServidor = Duration(seconds: 6);

/// Lecturas puntuales (`get()`, no `snapshots()`) de Firestore no caen
/// solas a la caché local cuando no hay conexión real: a diferencia de un
/// listener (que sí entrega la caché casi al instante), `get()` por
/// default intenta el servidor primero y puede tardar mucho — a veces
/// para siempre — en darse por vencido con una red que no funciona. Eso
/// deja pantallas enteras (crear actividad, mi equipo, a qué equipo
/// pertenezco) con el spinner girando sin ningún aviso.
///
/// Estas dos funciones envuelven ese `get()` con un plazo corto; si no
/// contestó a tiempo, se resuelve con lo que haya en la caché del
/// celular (puede ser nada, si nunca se leyó antes) en vez de seguir
/// esperando al servidor indefinidamente.
Future<QuerySnapshot<T>> consultarConRespaldo<T>(Query<T> query) async {
  try {
    return await query.get().timeout(_esperaServidor);
  } catch (_) {
    return query.get(const GetOptions(source: Source.cache));
  }
}

Future<DocumentSnapshot<T>> leerConRespaldo<T>(
  DocumentReference<T> referencia,
) async {
  try {
    return await referencia.get().timeout(_esperaServidor);
  } catch (_) {
    return referencia.get(const GetOptions(source: Source.cache));
  }
}
