import 'dart:async';

import 'package:flutter/material.dart';

/// Reemplazo del `CircularProgressIndicator` suelto en pantallas que
/// dependen de la primera lectura de Firestore (por ejemplo justo
/// después de reinstalar la app, cuando todavía no hay nada en la caché
/// local) — sin esto, quedan girando para siempre sin ninguna pista de
/// qué pasa si no hay conexión. El stream de abajo sigue escuchando
/// igual mientras tanto, así que apenas vuelva la conexión la pantalla
/// se actualiza sola, sin que haga falta ningún botón de "reintentar".
class EsperaConAviso extends StatefulWidget {
  const EsperaConAviso({super.key});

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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (_tardando) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Esto está tardando más de lo normal — revisá tu conexión a internet.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
