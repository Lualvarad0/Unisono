import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'acciones_dialogo.dart';

enum TipoDialogo { normal, destructivo }

/// Encabezado compartido por formularios y confirmaciones.
class EncabezadoDialogo extends StatelessWidget {
  const EncabezadoDialogo(this.titulo,
      {super.key, this.icono = Icons.edit_outlined, this.destructivo = false});
  final String titulo;
  final IconData icono;
  final bool destructivo;
  @override
  Widget build(BuildContext context) {
    final colores = ColoresAviso.of(context);
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
              radius: 22,
              backgroundColor: destructivo ? colores.peligroSuave : colores.infoSuave,
              child:
                  Icon(icono, size: 22, color: destructivo ? AppTheme.peligro : colores.infoTexto)),
          const SizedBox(height: 16),
          Text(titulo,
              textAlign: TextAlign.start,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))
        ]);
  }
}

/// Solo la acción primaria confirma, incluso si se cierra tocando fuera.
Future<bool> confirmar(BuildContext context,
    {required String titulo,
    required String mensaje,
    required String textoConfirmar,
    String textoCancelar = 'Cancelar',
    IconData? icono,
    TipoDialogo tipo = TipoDialogo.normal}) async {
  final peligro = tipo == TipoDialogo.destructivo;
  return await showDialog<bool>(
          context: context,
          builder: (ctx) => Dialog(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EncabezadoDialogo(titulo,
                            destructivo: peligro,
                            icono: icono ?? (peligro ? Icons.delete_outline : Icons.help_outline)),
                        const SizedBox(height: 8),
                        Text(mensaje,
                            style: TextStyle(
                                fontSize: 15,
                                height: 22 / 15,
                                color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 22),
                        AccionesDialogo(
                            destructivo: peligro,
                            textoSecundario: textoCancelar,
                            onSecundario: () => Navigator.pop(ctx, false),
                            textoPrimario: textoConfirmar,
                            onPrimario: () => Navigator.pop(ctx, true))
                      ])))) ??
      false;
}
