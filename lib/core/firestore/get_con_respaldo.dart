import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Cuánto esperar al servidor antes de resolver con lo que haya en la
/// caché local — ver [consultarConRespaldo] y [leerConRespaldo].
const _esperaServidor = Duration(seconds: 6);

/// Último plazo, solo cuando NI el servidor respondió a tiempo NI hay
/// nada en la caché — ver el comentario grande más abajo.
const _esperaFinal = Duration(seconds: 20);

/// Lecturas puntuales (`get()`, no `snapshots()`) de Firestore no caen
/// solas a la caché local cuando no hay conexión real: a diferencia de un
/// listener (que sí entrega la caché casi al instante), `get()` por
/// default intenta el servidor primero y puede tardar mucho — a veces
/// para siempre — en darse por vencido con una red que no funciona. Eso
/// deja pantallas enteras (crear actividad, mi equipo, a qué equipo
/// pertenezco) con el spinner girando sin ningún aviso.
///
/// Reporte en vivo del 2026-11-28: un celular con internet real
/// (confirmado — otras apps cargaban bien) se quedó colgado en "Nueva
/// actividad", que depende de un `get()` puntual, mientras que pantallas
/// con listas (`watchAll`/`snapshots()`) sí cargaban. El release 0.3.4
/// cambió el intento "hablar con el servidor" para usar `snapshots()`
/// en vez de `get()` suponiendo que ESE era el canal roto — pero el
/// mismo celular siguió colgado en 0.3.4, ahora en TODAS las pantallas
/// (ver reporte posterior). O sea: no hay forma de saber desde acá cuál
/// de los dos canales de Firestore (petición puntual vs. canal de
/// escucha) es el que no responde en una red dada — cambiar de uno a
/// otro fue apostar a ciegas, dos veces. Por eso ahora se intentan los
/// DOS en paralelo (`Future.any`) y se toma el que conteste primero: ya
/// no importa cuál de los dos falla en un celular puntual.
///
/// Si ninguno contestó a tiempo, se resuelve con lo que haya en la
/// caché del celular. Pero `get(source: Source.cache)` no devuelve
/// "nada" cuando la caché está vacía (primera vez que se pide ESTE dato
/// puntual en ESTE celular, ej. recién instalado o un equipo nuevo) —
/// Firestore tira una excepción en ese caso, no una lista/doc vacío. Si
/// ESO también falla, se da un último plazo (más largo, pero
/// [_esperaFinal], NUNCA sin límite) a los dos canales de nuevo — antes
/// de esto el último intento no tenía ningún plazo, lo que significaba
/// que una red realmente rota dejaba la pantalla colgada para siempre
/// sin ningún aviso (el reporte de "media hora colgado" de este mismo
/// día). Si ni así contesta, se deja que la excepción suba: las
/// pantallas que dependen de esto SIEMPRE tienen que manejar ese caso
/// mostrando un aviso y un botón "Reintentar" (ver `EsperaConAviso`) en
/// vez de confiar en que esto resuelva solo tarde o temprano.
Future<QuerySnapshot<T>> consultarConRespaldo<T>(Query<T> query) async {
  Future<QuerySnapshot<T>> intentoEnVivo() =>
      Future.any([query.get(), query.snapshots().first]);

  try {
    return await intentoEnVivo().timeout(_esperaServidor);
  } catch (_) {
    try {
      return await query.get(const GetOptions(source: Source.cache));
    } catch (_) {
      return await intentoEnVivo().timeout(_esperaFinal);
    }
  }
}

Future<DocumentSnapshot<T>> leerConRespaldo<T>(
  DocumentReference<T> referencia,
) async {
  Future<DocumentSnapshot<T>> intentoEnVivo() =>
      Future.any([referencia.get(), referencia.snapshots().first]);

  try {
    return await intentoEnVivo().timeout(_esperaServidor);
  } catch (_) {
    try {
      return await referencia.get(const GetOptions(source: Source.cache));
    } catch (_) {
      return await intentoEnVivo().timeout(_esperaFinal);
    }
  }
}
