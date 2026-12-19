import 'dart:async';

import 'package:flutter/material.dart';

/// Reemplazo del `CircularProgressIndicator` suelto en pantallas que
/// dependen de la primera lectura de Firestore (por ejemplo justo
/// después de reinstalar la app, cuando todavía no hay nada en la caché
/// local) — sin esto, quedan girando para siempre sin ninguna pista de
/// qué pasa si no hay conexión.
///
/// Cuando esto envuelve un `StreamBuilder` (`watchAll`), el stream de
/// abajo sigue escuchando igual mientras tanto, así que apenas vuelva la
/// conexión la pantalla se actualiza sola — ahí [onReintentar] se puede
/// dejar sin pasar. Pero cuando envuelve un `FutureBuilder` (una lectura
/// puntual armada una sola vez en `initState`, ej. `AgregarActividadScreen`),
/// si esa lectura nunca contesta no hay ningún reintento automático
/// posible: sin [onReintentar] la pantalla queda colgada para siempre
/// sin salida, aunque la conexión vuelva — ver reporte de la prueba en
/// vivo del 2026-11-28 (media hora colgado en "Nueva actividad").
class EsperaConAviso extends StatefulWidget {
  const EsperaConAviso({super.key, this.onReintentar});

  final VoidCallback? onReintentar;

  @override
  State<EsperaConAviso> createState() => _EsperaConAvisoState();
}

class _EsperaConAvisoState extends State<EsperaConAviso> {
  bool _tardando = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _tardando = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Center(
        child: SingleChildScrollView(
            child: Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const SizedBox.square(dimension: 36, child: CircularProgressIndicator()),
                      if (_tardando) ...[
                        const SizedBox(height: 16),
                        const Text('Está tardando más de lo normal',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Text('Revisa tu conexión a internet.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(fontSize: 13, color: tema.colorScheme.onSurfaceVariant)),
                        if (widget.onReintentar != null) ...[
                          const SizedBox(height: 12),
                          OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10))),
                              onPressed: widget.onReintentar,
                              child: const Text('Reintentar'))
                        ]
                      ]
                    ])))));
  }
}
