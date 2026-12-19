import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Franja superior con degradado azul y ondas de sonido animadas — el
/// encabezado del estilo visual nuevo, usado por primera vez en En vivo
/// (`EntradaServicio`, `VistaEnVivoScreen`) y pensado para reutilizarse en
/// otras pantallas.
class FranjaOndas extends StatefulWidget {
  const FranjaOndas(
      {super.key,
      required this.child,
      this.alto = 250,
      this.animar = true,
      this.radioInferior = 32});
  final Widget child;
  final double alto;
  final bool animar;
  final double radioInferior;

  /// Nunca blanco con opacidad: a esta tonalidad, un blanco translúcido no
  /// llega al contraste mínimo sobre el degradado — ver criterios de
  /// aceptación de En vivo (estilo nuevo).
  static const textoSecundario = Color(0xFFD6E2FF);

  static const _claro = [Color(0xFF163FA8), Color(0xFF1F55D0), Color(0xFF2F6FED)];
  static const _oscuro = [Color(0xFF0B1D52), Color(0xFF143488), Color(0xFF1F4FBF)];

  // mcm(7, 11) = 77 s: un solo controller cubre un número entero de ciclos
  // de ambas ondas (7 s y 11 s) y el bucle no da saltos al repetirse.
  static const _duracionCiclo = Duration(seconds: 77);

  @override
  State<FranjaOndas> createState() => _FranjaOndasState();
}

class _FranjaOndasState extends State<FranjaOndas> with SingleTickerProviderStateMixin {
  late final _controlador =
      AnimationController(vsync: this, duration: FranjaOndas._duracionCiclo);

  bool get _animar => widget.animar && !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(widget.radioInferior)),
        child: Container(
            width: double.infinity,
            height: widget.alto,
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    // ~165°: casi vertical, apenas inclinado.
                    begin: const Alignment(-0.26, -0.97),
                    end: const Alignment(0.26, 0.97),
                    colors: oscuro ? FranjaOndas._oscuro : FranjaOndas._claro)),
            child: Stack(fit: StackFit.expand, children: [
              RepaintBoundary(
                  child: AnimatedBuilder(
                      animation: _controlador,
                      builder: (context, _) => CustomPaint(
                          painter: OndasPainter(_animar ? _controlador.value : 0)))),
              SafeArea(
                  bottom: false,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20), child: widget.child))
            ])));
  }
}

/// Dos ondas senoidales blancas cerca del borde inferior de `FranjaOndas`,
/// desplazándose en bucle a 7 s y 11 s por ciclo respectivamente.
@visibleForTesting
class OndasPainter extends CustomPainter {
  const OndasPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    void onda(double periodoSegundos, double opacidad, double amplitud, double baseY) {
      final ciclos = FranjaOndas._duracionCiclo.inMilliseconds / 1000 / periodoSegundos;
      final fase = t * ciclos * 2 * math.pi;
      final trazo = Paint()
        ..color = Colors.white.withValues(alpha: opacidad)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      final camino = Path();
      for (var x = 0.0; x <= size.width; x += 4) {
        final y = baseY + amplitud * math.sin(2 * math.pi * x / size.width * 2 + fase);
        if (x == 0) {
          camino.moveTo(x, y);
        } else {
          camino.lineTo(x, y);
        }
      }
      canvas.drawPath(camino, trazo);
    }

    onda(7, .14, 8, size.height * .8);
    onda(11, .06, 10, size.height * .9);
  }

  @override
  bool shouldRepaint(covariant OndasPainter old) => old.t != t;
}
