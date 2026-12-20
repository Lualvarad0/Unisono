import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/genero_colores.dart';
import '../../core/theme/app_theme.dart';
import '../../models/bloque_setlist.dart';
import '../../models/ritmo.dart';

export '../../core/theme/tema_setlist.dart';

Color azulSetlist(BuildContext context) => AppTheme.colorAcorde(Theme.of(context).brightness);

/// Mismo color en todos lados para un bloque: el de `bloque.color` si se
/// eligió uno a mano, si no el de su primer género (`colorDeGenero`), y si
/// no tiene género el azul de acorde del tema.
Color colorDeBloque(BuildContext context, BloqueSetlist bloque, List<Ritmo> ritmos) {
  return bloque.color != null
      ? Color(bloque.color!)
      : bloque.ritmoIds.isEmpty
          ? azulSetlist(context)
          : colorDeGenero(ritmos, bloque.ritmoIds.first);
}

class PuntoBloque extends StatelessWidget {
  const PuntoBloque(this.bloque, this.ritmos, {super.key});
  final BloqueSetlist bloque;
  final List<Ritmo> ritmos;
  @override
  Widget build(BuildContext context) {
    final color = colorDeBloque(context, bloque, ritmos);
    return Container(
        width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}

class MarcoPunteado extends StatelessWidget {
  const MarcoPunteado({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(foregroundPainter: _Borde(Theme.of(context).colorScheme.outline), child: child);
}

class _Borde extends CustomPainter {
  const _Borde(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final trazo = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final camino = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)));
    for (final m in camino.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), trazo);
      }
    }
  }

  @override
  bool shouldRepaint(_Borde old) => old.color != color;
}

String filtrosBloque(BloqueSetlist b, List<Ritmo> ritmos) => b.ritmoIds.isEmpty
    ? 'Todos'
    : b.ritmoIds
        .map((id) => ritmos.where((r) => r.id == id).firstOrNull?.nombre ?? 'Género eliminado')
        .join(', ');
