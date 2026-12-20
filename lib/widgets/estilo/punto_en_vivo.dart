import 'package:flutter/material.dart';

/// Punto verde que late — indicador de "esto está pasando ahora" junto a
/// textos como "En vivo". Respeta "reducir animaciones" del sistema
/// (`MediaQuery.disableAnimationsOf`): queda fijo en su opacidad máxima.
class PuntoEnVivo extends StatefulWidget {
  const PuntoEnVivo({super.key, this.tamano = 8, this.animar = true});
  final double tamano;
  final bool animar;

  static const color = Color(0xFF2BB673);

  @override
  State<PuntoEnVivo> createState() => _PuntoEnVivoState();
}

class _PuntoEnVivoState extends State<PuntoEnVivo> with SingleTickerProviderStateMixin {
  late final _controlador =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  bool get _animar => widget.animar && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animar && !_controlador.isAnimating) {
      _controlador.repeat(reverse: true);
    } else if (!_animar && _controlador.isAnimating) {
      _controlador.stop();
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) {
        final opacidad = _animar ? 0.35 + 0.65 * _controlador.value : 1.0;
        return Container(
            width: widget.tamano,
            height: widget.tamano,
            decoration: BoxDecoration(
                color: PuntoEnVivo.color.withValues(alpha: opacidad), shape: BoxShape.circle));
      });
}
