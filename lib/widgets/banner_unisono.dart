import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

enum TonoBanner { info, neutro }

/// Aviso persistente sobre el contenido de la pantalla.
class BannerUnisono extends StatelessWidget {
  const BannerUnisono(
      {super.key,
      required this.icono,
      required this.titulo,
      required this.mensaje,
      this.acciones = const [],
      this.tono = TonoBanner.info});
  final IconData icono;
  final String titulo, mensaje;
  final List<Widget> acciones;
  final TonoBanner tono;
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final a = ColoresAviso.of(context);
    final info = tono == TonoBanner.info;
    final estilo = ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
        shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))));
    return Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: info ? a.infoSuave : c.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icono, size: 22, color: info ? a.infoTexto : c.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (mensaje.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(mensaje, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant))),
            if (acciones.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Theme(
                      data: tema.copyWith(
                          filledButtonTheme: FilledButtonThemeData(
                              style: tema.filledButtonTheme.style?.merge(estilo) ?? estilo),
                          outlinedButtonTheme: OutlinedButtonThemeData(
                              style: tema.outlinedButtonTheme.style?.merge(estilo) ?? estilo)),
                      child: Wrap(spacing: 8, runSpacing: 6, children: acciones)))
          ]))
        ]));
  }
}
