import 'package:flutter/material.dart';
import '../../widgets/hoja_tono.dart';

Future<({String tono, bool transponer})?> elegirCambio(
    BuildContext context, String actual, bool hayAcordes,
    {String? sugerido, String? elegido}) async {
  final nuevo = elegido ?? await mostrarHojaTono(context, sugerido ?? actual);
  if (nuevo == null || nuevo == actual || !context.mounted) return null;
  final mover = hayAcordes && actual.endsWith('m') == nuevo.endsWith('m')
      ? await showModalBottomSheet<bool>(
          context: context,
          sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
              ? AnimationStyle.noAnimation
              : null,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(
                    selected: true,
                    leading: const Icon(Icons.check_circle_outline),
                    title: const Text('Solo corregir el tono'),
                    subtitle: const Text(
                        'Usa esto si escribiste bien los acordes pero marcaste mal el tono.'),
                    onTap: () => Navigator.pop(ctx, false)),
                ListTile(
                    leading: const Icon(Icons.swap_vert),
                    title: const Text('Transponer los acordes'),
                    subtitle:
                        const Text('Mueve todos los acordes al tono nuevo.'),
                    onTap: () => Navigator.pop(ctx, true))
              ])))
      : false;
  return mover == null ? null : (tono: nuevo, transponer: mover);
}

class Punteado extends StatelessWidget {
  const Punteado(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _Borde(Theme.of(context).colorScheme.outline), child: child);
}

class _Borde extends CustomPainter {
  _Borde(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pintura = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    final curva = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(12)));
    for (final tramo in curva.computeMetrics()) {
      for (double i = 0; i < tramo.length; i += 7) {
        canvas.drawPath(tramo.extractPath(i, i + 4), pintura);
      }
    }
  }

  @override
  bool shouldRepaint(_Borde oldDelegate) => color != oldDelegate.color;
}

Widget ficha(String texto, bool activa, VoidCallback? pulsar,
        {Color? punto, bool suave = false}) =>
    Builder(builder: (context) {
      final c = Theme.of(context).colorScheme;
      return Padding(
          padding: const EdgeInsets.only(right: 6),
          child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: const StadiumBorder(),
                  side:
                      BorderSide(color: activa ? c.primary : c.outlineVariant),
                  foregroundColor:
                      activa ? (suave ? c.primary : Colors.white) : c.onSurface,
                  backgroundColor: activa
                      ? c.primary.withValues(alpha: suave ? .12 : 1)
                      : c.surface),
              onPressed: pulsar,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (activa && suave)
                  const Icon(Icons.check, size: 16)
                else if (punto != null)
                  CircleAvatar(radius: 4, backgroundColor: punto),
                if (punto != null) const SizedBox(width: 6),
                Text(texto,
                    style: TextStyle(
                        fontWeight: activa ? FontWeight.w700 : FontWeight.w500))
              ])));
    });
