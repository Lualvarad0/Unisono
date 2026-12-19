import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Pastilla "− G +" para transportar de a un semitono — reemplaza tanto
/// la grilla de 12 notas de `DetalleAlabanzaScreen` como el stepper de
/// ancho completo de `_DialogoEntradaSetlist`, un solo control en toda
/// la app para "subir/bajar el tono".
///
/// Cada toque mueve un semitono (medio tono) nada más — no hay un botón
/// aparte para "un tono entero": tocar dos veces ya cubre eso, y
/// mantenerlo así de simple evita cuatro botones donde alcanza con dos.
class SelectorTonalidad extends StatelessWidget {
  const SelectorTonalidad({
    super.key,
    required this.tono,
    required this.onBajar,
    required this.onSubir,
    this.estiloTono,
    this.tamanoBoton = 36,
  });

  final String tono;
  final VoidCallback onBajar;
  final VoidCallback onSubir;

  /// Estilo del texto del tono. `null` = el tamaño chico de siempre
  /// (`titleMedium`) — la Vista de canción (Paso 5) pasa uno propio, más
  /// grande, para que el tono se note de un vistazo.
  final TextStyle? estiloTono;

  /// Lado del botón −/+, cuadrado. 36 de siempre; la Vista de canción pasa
  /// 44 para cumplir el mínimo táctil de accesibilidad.
  final double tamanoBoton;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _BotonTono(
            icon: Icons.remove,
            onPressed: onBajar,
            tooltip: 'Bajar medio tono',
            tamano: tamanoBoton,
          ),
          SizedBox(
            width: 40,
            child: Text(
              tono,
              textAlign: TextAlign.center,
              style: estiloTono ??
                  tema.textTheme.titleMedium?.copyWith(
                    color: AppTheme.colorAcorde(tema.brightness),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          _BotonTono(
            icon: Icons.add,
            onPressed: onSubir,
            tooltip: 'Subir medio tono',
            tamano: tamanoBoton,
          ),
        ],
      ),
    );
  }
}

class _BotonTono extends StatelessWidget {
  const _BotonTono({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    required this.tamano,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return IconButton(
      icon: Icon(icon, size: 18),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: tema.colorScheme.onSurface,
        backgroundColor: tema.brightness == Brightness.dark
            ? AppTheme.fichaAcordeOscuro
            : tema.colorScheme.surfaceContainer,
        minimumSize: Size.square(tamano),
        shape: const CircleBorder(),
      ),
    );
  }
}
