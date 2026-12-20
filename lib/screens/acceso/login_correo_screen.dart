import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/screens/acceso/crear_cuenta_screen.dart';
import 'package:app_alabanzas/screens/acceso/recuperar_contrasena_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';

/// Entrar con correo y contraseña — separada de `LoginScreen` (que solo
/// elige el método) para no mezclar ambos pasos en una pantalla larga.
class LoginCorreoScreen extends StatefulWidget {
  const LoginCorreoScreen({super.key});

  @override
  State<LoginCorreoScreen> createState() => _LoginCorreoScreenState();
}

class _LoginCorreoScreenState extends State<LoginCorreoScreen> {
  final _emailController = TextEditingController();
  final _contrasenaController = TextEditingController();

  bool _enviando = false;
  bool _enviandoGoogle = false;
  String? _errorCorreo;
  String? _errorContrasena;
  String? _errorGeneral;
  bool _avisoSinConexion = false;

  bool get _bloqueado => _enviando || _enviandoGoogle;

  @override
  void dispose() {
    _emailController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  void _limpiarErrores() {
    _errorCorreo = null;
    _errorContrasena = null;
    _errorGeneral = null;
    _avisoSinConexion = false;
  }

  void _repartirError(AutenticacionExcepcion e) {
    if (e.sinConexion) {
      _avisoSinConexion = true;
    } else if (e.mensaje == 'Ese correo no parece válido.' ||
        e.mensaje == 'No hay ninguna cuenta con ese correo.') {
      _errorCorreo = e.mensaje.contains('válido')
          ? 'Falta algo después de la arroba — revisa cómo lo escribiste.'
          : e.mensaje;
    } else if (e.mensaje.contains('contraseña') || e.mensaje == 'Correo o contraseña incorrectos.') {
      _errorContrasena = 'No coincide. Revísala o toca ¿Olvidaste tu contraseña?';
    } else {
      _errorGeneral = e.mensaje;
    }
  }

  Future<void> _entrar() async {
    if (_bloqueado) return;
    final email = _emailController.text.trim();
    if (!email.contains('@') || email.split('@').last.isEmpty) {
      setState(() {
        _limpiarErrores();
        _errorCorreo = 'Falta algo después de la arroba — revisa cómo lo escribiste.';
      });
      return;
    }
    setState(() {
      _limpiarErrores();
      _enviando = true;
    });
    try {
      await context.read<AutenticacionService>().iniciarSesion(
            email: email,
            contrasena: _contrasenaController.text,
          );
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AutenticacionExcepcion catch (e) {
      setState(() => _repartirError(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _entrarConGoogle() async {
    if (_bloqueado) return;
    setState(() {
      _limpiarErrores();
      _enviandoGoogle = true;
    });
    try {
      final entro = await context.read<AutenticacionService>().iniciarSesionConGoogle();
      if (!entro || !mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AutenticacionExcepcion catch (e) {
      setState(() => _repartirError(e));
    } finally {
      if (mounted) setState(() => _enviandoGoogle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final avisos = ColoresAviso.of(context);
    return PantallaAcceso(
      encabezado: const EncabezadoAcceso(
        titulo: 'Qué bueno verte',
        subtitulo: 'Entra con el correo de tu cuenta.',
        icono: Icon(Icons.waving_hand_outlined, color: Colors.white, size: 26),
      ),
      tarjeta: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoAccesoConIcono(
            controller: _emailController,
            hint: 'Correo',
            icono: Icons.mail_outline,
            enabled: !_bloqueado,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            error: _errorCorreo,
          ),
          const SizedBox(height: 14),
          CampoAccesoConIcono(
            controller: _contrasenaController,
            hint: 'Contraseña',
            icono: Icons.lock_outline,
            esContrasena: true,
            enabled: !_bloqueado,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _entrar(),
            error: _errorContrasena,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _bloqueado
                  ? null
                  : () => Navigator.of(context).push(rutaAcceso(const RecuperarContrasenaScreen())),
              child: const Text('¿Olvidaste tu contraseña?'),
            ),
          ),
          if (_avisoSinConexion) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: avisos.ambarSuave,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.wifi_off, size: 18, color: avisos.ambarTexto),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Para entrar la primera vez necesitas internet; '
                      'después la app funciona sin él.',
                      style: TextStyle(fontSize: 13, color: avisos.ambarTexto),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_errorGeneral != null) ...[
            Text(_errorGeneral!, textAlign: TextAlign.center, style: TextStyle(color: tema.colorScheme.error)),
            const SizedBox(height: 10),
          ],
          SizedBox(
            height: 56,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radio),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2F6FED).withValues(alpha: .32),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: FilledButton(
                onPressed: _bloqueado ? null : _entrar,
                child: _enviando
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                          ),
                          SizedBox(width: 12),
                          Text('Entrando…'),
                        ],
                      )
                    : const Text('Entrar'),
              ),
            ),
          ),
        ],
      ),
      debajo: [
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Divider(color: tema.colorScheme.outlineVariant)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('o', style: TextStyle(color: tema.colorScheme.onSurfaceVariant)),
            ),
            Expanded(child: Divider(color: tema.colorScheme.outlineVariant)),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: OutlinedButton.icon(
            onPressed: _bloqueado ? null : _entrarConGoogle,
            icon: _enviandoGoogle
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : const Icon(Icons.g_mobiledata, color: Color(0xFF4285F4)),
            label: const Text('Continuar con Google'),
          ),
        ),
      ],
      pie: TextButton(
        onPressed: _bloqueado
            ? null
            : () => Navigator.of(context).push(rutaAcceso(const CrearCuentaScreen())),
        child: const Text('¿No tienes cuenta? Crea una'),
      ),
    );
  }
}
