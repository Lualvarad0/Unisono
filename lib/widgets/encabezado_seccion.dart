import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Encabezado de sección chico, en mayúsculas — mismo estilo que
/// "RECIENTES"/"PRÓXIMO SERVICIO" en Home, para que el mismo patrón
/// visual signifique lo mismo ("acá empieza un grupo nuevo de campos")
/// en toda la app: formularios largos sin ninguna separación visual son
/// justo lo que hacía difícil de entender "Nueva alabanza" antes de esto.
///
/// En el acento de la app (no gris neutro como el resto del texto
/// secundario) y en Tinos — la alternativa de Google Fonts
/// metric-compatible con Times New Roman — en vez de Inter: un
/// contraste de estilo a propósito (serif chico sobre cuerpo sans) para
/// que esta etiqueta se distinga de un subtítulo cualquiera.
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Text(
      texto,
      style: GoogleFonts.tinos(
        textStyle: tema.textTheme.labelLarge?.copyWith(
          color: tema.colorScheme.primary,
          letterSpacing: 0.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
