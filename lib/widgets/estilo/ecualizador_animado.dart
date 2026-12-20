import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Barras que suben y bajan como un ecualizador — "logo vivo" junto al
/// nombre de la app y, quieto (`animar: false`), indicador de "todavía no
/// suena nada". Respeta "reducir animaciones" del sistema.
class EcualizadorAnimado extends StatefulWidget {
  const EcualizadorAnimado({super.key, this.barras = 5, this.alto = 24, this.color, this.animar = true});
  final int barras;
  final double alto;
  final Color? color;
  final bool animar;

  static const _ciclo = Duration(milliseconds: 1100);
  static const _desfase = Duration(milliseconds: 130);

  @override
  State<EcualizadorAnimado> createState() => _EcualizadorAnimadoState();
}

class _EcualizadorAnimadoState extends State<EcualizadorAnimado>
    with SingleTickerProviderStateMixin {
  late final _controlador = AnimationController(vsync: this, duration: EcualizadorAnimado._ciclo);

  bool get _animar => widget.animar && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sincronizar();
  }

  @override
  void didUpdateWidget(covariant EcualizadorAnimado old) {
    super.didUpdateWidget(old);
    _sincronizar();
  }

  void _sincronizar() {
    if (_animar && !_controlador.isAnimating) {
      _controlador.repeat();
    } else if (!_animar && _controlador.isAnimating) {
      _controlador.stop();
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  double _escala(int indice) {
    if (!_animar) return 0.7;
    final desfase = EcualizadorAnimado._desfase.inMilliseconds *
        indice /
        EcualizadorAnimado._ciclo.inMilliseconds;
    final fase = (_controlador.value + desfase) % 1.0;
    return 0.45 + 0.55 * (0.5 + 0.5 * math.sin(2 * math.pi * fase));
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    return RepaintBoundary(
        child: AnimatedBuilder(
            animation: _controlador,
            builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < widget.barras; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    SizedBox(
                        width: 4,
                        height: widget.alto,
                        child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                                height: widget.alto * _escala(i),
                                decoration: BoxDecoration(
                                    color: color, borderRadius: BorderRadius.circular(2)))))
                  ]
                ])));
  }
}
