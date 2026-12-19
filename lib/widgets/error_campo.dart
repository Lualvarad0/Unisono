import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Mueve el foco después de reservar espacio para el mensaje.
void enfocarError(FocusNode foco) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final contexto = foco.context;
    if (contexto == null) return;
    foco.requestFocus();
    Scrollable.ensureVisible(contexto,
        alignment: 0.35, duration: const Duration(milliseconds: 250));
  });
}

/// Conserva el error hasta que cambia el texto del campo.
class ControlCampo extends TextEditingController {
  ControlCampo({super.text}) {
    addListener(() {
      if (_rechazado != text && _error != null) {
        _error = null;
        _actualizar?.call();
        _actualizar = null;
      }
    });
  }
  final foco = FocusNode();
  String? _error, _rechazado;
  VoidCallback? _actualizar;
  void marcar(String mensaje, VoidCallback actualizar) {
    _rechazado = text;
    _error = mensaje;
    _actualizar = actualizar;
    actualizar();
    enfocarError(foco);
  }

  InputDecoration decorar(InputDecoration base) =>
      base.copyWith(error: _error == null ? null : ErrorCampo(_error!));
  @override
  void dispose() {
    foco.dispose();
    super.dispose();
  }
}

class ErrorCampo extends StatelessWidget {
  const ErrorCampo(this.mensaje, {super.key});
  final String mensaje;
  @override
  Widget build(BuildContext context) {
    final color = ColoresAviso.of(context).peligroTexto;
    return Row(children: [
      Icon(Icons.error_outline, size: 16, color: color),
      const SizedBox(width: 5),
      Expanded(
          child: Text(mensaje,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: color)))
    ]);
  }
}
