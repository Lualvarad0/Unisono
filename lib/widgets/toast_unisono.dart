import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

enum TipoToast { exito, info, error, deshacer }

/// Reemplaza el aviso visible sin acumular mensajes pendientes.
void mostrarToast(BuildContext context, String mensaje,
    {TipoToast tipo = TipoToast.info,
    String? textoAccion,
    VoidCallback? onAccion,
    Duration? duracion}) {
  final (icono, color, segundos) = switch (tipo) {
    TipoToast.exito => (Icons.check, const Color(0xff7bd88f), 3),
    TipoToast.info => (Icons.info_outline, AppTheme.toastAccion, 4),
    TipoToast.error => (Icons.error_outline, const Color(0xffff8fa3), 6),
    TipoToast.deshacer => (Icons.delete_outline, const Color(0xffa1a1aa), 6)
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        persist: false,
        duration: duracion ?? Duration(seconds: segundos),
        content: Row(children: [
          CircleAvatar(
              radius: 14,
              backgroundColor: color,
              child: Icon(icono, size: 16, color: const Color(0xff1c1c1f))),
          const SizedBox(width: 10),
          Expanded(child: Text(mensaje.trimRight().replaceFirst(RegExp(r'\.$'), '')))
        ]),
        action: textoAccion != null && onAccion != null
            ? SnackBarAction(label: textoAccion, onPressed: onAccion)
            : null));
}
