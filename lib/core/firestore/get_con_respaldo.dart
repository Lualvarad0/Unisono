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
/// celular. Pero `get(source: Source.cache)` no devuelve "nada" cuando
/// la caché está vacía (primera vez que se pide ESTE dato puntual en
/// ESTE celular, ej. recién instalado o un equipo nuevo) — Firestore
/// tira una excepción en ese caso, no una lista/doc vacío. Sin este
/// tercer intento, esa excepción quedaba sin atrapar: la pantalla se
/// congelaba mostrando el aviso de "revisá tu conexión" para siempre,
/// CON o SIN internet real, porque el problema nunca fue la conexión —
/// era la caché vacía reventando en vez de reintentar (ver reporte de
/// la prueba en vivo del 2026-11-28, después de publicar 0.3.2). Si
/// hay señal de verdad, este tercer intento (sin plazo) va a resolver
/// apenas el pedido llegue al servidor; si no hay señal en absoluto, se
/// queda esperando — que es lo correcto, en vez de morir con un error.
Future<QuerySnapshot<T>> consultarConRespaldo<T>(Query<T> query) async {
  try {
    return await query.get().timeout(_esperaServidor);
  } catch (_) {
    try {
      return await query.get(const GetOptions(source: Source.cache));
    } catch (_) {
      return query.get();
    }
  }
}

Future<DocumentSnapshot<T>> leerConRespaldo<T>(
  DocumentReference<T> referencia,
) async {
  try {
    return await referencia.get().timeout(_esperaServidor);
  } catch (_) {
    try {
      return await referencia.get(const GetOptions(source: Source.cache));
    } catch (_) {
      return referencia.get();
    }
  }
}
