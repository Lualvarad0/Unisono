import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Encabezado de sección chico, en mayúsculas — mismo estilo que
/// "RECIENTES"/"PRÓXIMO SERVICIO" en Home, para que el mismo patrón
/// visual signifique lo mismo ("acá empieza un grupo nuevo de campos")
/// en toda la app: formularios largos sin ninguna separación visual son
/// justo lo que hacía difícil de entender "Nueva alabanza" antes de esto.
///
/// En el acento de la app (no gris neutro como el resto del texto
/// secundario) y en Poppins extra negrita — en vez de Inter: un
/// contraste de estilo a propósito para que esta etiqueta se distinga
/// de un subtítulo cualquiera (antes probamos Tinos/serif, pero no
/// convenció — esto pide bien marcado "negrita y otro tipo de letra").
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Text(
      texto,
      style: GoogleFonts.poppins(
        textStyle: tema.textTheme.labelLarge?.copyWith(
          color: tema.colorScheme.primary,
          letterSpacing: 0.5,
        ),
        fontWeight: FontWeight.w800,
      ),
    );
  }
}
