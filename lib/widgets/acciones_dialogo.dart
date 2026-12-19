import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Las dos acciones de un diálogo, del mismo tamaño — a propósito distinto
/// del patrón Material típico (`TextButton` + `FilledButton`), donde la
/// opción secundaria queda visualmente más chica/discreta que la
/// principal. Acá las dos pesan igual: quien lee el diálogo elige entre
/// dos opciones reales, no entre "la obvia" y "la de escape".
class AccionesDialogo extends StatelessWidget {
  const AccionesDialogo({
    super.key,
    this.destructivo = false,
    required this.textoSecundario,
    required this.onSecundario,
    required this.textoPrimario,
    required this.onPrimario,
  });

  /// La opción de cerrar sin confirmar (ej. "Cancelar", "Seguir editando").
  final bool destructivo;
  final String textoSecundario;
  final VoidCallback? onSecundario;

  /// La opción que confirma la acción del diálogo.
  final String textoPrimario;
  final VoidCallback? onPrimario;

  @override
  Widget build(BuildContext context) {
    final estilo = ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
        shape:
            WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        textStyle:
            const WidgetStatePropertyAll(TextStyle(fontSize: 15, fontWeight: FontWeight.w600)));
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            style: estilo,
            onPressed: onSecundario,
            child: Text(textoSecundario, textAlign: TextAlign.center),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            style: destructivo
                ? estilo.copyWith(
                    backgroundColor: const WidgetStatePropertyAll(AppTheme.peligro),
                    foregroundColor: const WidgetStatePropertyAll(Colors.white))
                : estilo,
            onPressed: onPrimario,
            child: Text(textoPrimario, textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}
