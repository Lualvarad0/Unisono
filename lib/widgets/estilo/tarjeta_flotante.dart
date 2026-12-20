import 'package:flutter/material.dart';

/// Tarjeta blanca (de la superficie del tema) con sombra suave, pensada
/// para montarse sobre `FranjaOndas` — ver `en_vivo_screen.dart`, primera
/// pantalla en usarla.
class TarjetaFlotante extends StatelessWidget {
  const TarjetaFlotante(
      {super.key, required this.child, this.margin = EdgeInsets.zero, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final EdgeInsets margin;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                  color: oscuro
                      ? Colors.black.withValues(alpha: .45)
                      : const Color(0xFF14285A).withValues(alpha: .14),
                  blurRadius: 30,
                  offset: const Offset(0, 12))
            ]),
        child: child);
  }
}
