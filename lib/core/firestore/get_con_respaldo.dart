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
/// El intento "hablar con el servidor" de acá abajo usa `snapshots().first`
/// y no `get()` a propósito: en la prueba en vivo del 2026-11-28 un
/// celular con internet real (confirmado — otras apps cargaban bien)
/// se quedó más de media hora colgado en "Nueva actividad", que depende
/// de un `get()` puntual. Las pantallas que ya usan `snapshots()` (listas
/// con `watchAll`) sí cargaban para ese mismo celular — el canal de
/// listener de Firestore respondía, el de lectura puntual no. No hay
/// forma de confirmar la causa exacta sin poder inspeccionar ese celular,
/// pero esto hace que TODA lectura pase por el mismo canal que ya se
/// probó que funciona, en vez de dos caminos distintos.
///
/// Sigue con el mismo plazo corto + respaldo de caché que antes; si no
/// contestó a tiempo, se resuelve con lo que haya en la caché del
/// celular. Pero `get(source: Source.cache)` no devuelve "nada" cuando
/// la caché está vacía (primera vez que se pide ESTE dato puntual en
/// ESTE celular, ej. recién instalado o un equipo nuevo) — Firestore
/// tira una excepción en ese caso, no una lista/doc vacío. Sin un tercer
/// intento, esa excepción quedaba sin atrapar: la pantalla se congelaba
/// mostrando el aviso de "revisá tu conexión" para siempre. Si hay señal
/// de verdad, ese tercer intento (sin plazo) va a resolver apenas el
/// pedido llegue al servidor; si no hay señal en absoluto, se queda
/// esperando — que es lo correcto, en vez de morir con un error (por
/// eso `EsperaConAviso` en las pantallas que dependen de esto ofrece un
/// botón "Reintentar": nada de este archivo puede garantizar que una
/// red rota se arregle sola).
Future<QuerySnapshot<T>> consultarConRespaldo<T>(Query<T> query) async {
  try {
    return await query.snapshots().first.timeout(_esperaServidor);
  } catch (_) {
    try {
      return await query.get(const GetOptions(source: Source.cache));
    } catch (_) {
      return query.snapshots().first;
    }
  }
}

Future<DocumentSnapshot<T>> leerConRespaldo<T>(
  DocumentReference<T> referencia,
) async {
  try {
    return await referencia.snapshots().first.timeout(_esperaServidor);
  } catch (_) {
    try {
      return await referencia.get(const GetOptions(source: Source.cache));
    } catch (_) {
      return referencia.snapshots().first;
    }
  }
}
