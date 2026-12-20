import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/screens/acceso/login_correo_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';

class CrearCuentaScreen extends StatefulWidget {
  const CrearCuentaScreen({super.key});

  @override
  State<CrearCuentaScreen> createState() => _CrearCuentaScreenState();
}

/// No vive en `AutenticacionService` porque es una regla de UI (qué se deja
/// escribir en Crear cuenta), no una regla de negocio — Firebase Auth
/// acepta cualquier contraseña de 6+ caracteres, esto es más estricto a
/// propósito para evitar contraseñas débiles o compuestas solo de
/// espacios.
String? _validarContrasenaFuerte(String? valor) {
  if (valor == null || valor.trim().isEmpty) {
    return 'Ingresa una contraseña';
  }
  if (valor.trim() != valor) {
    return 'No puede empezar ni terminar con un espacio';
  }
  if (valor.length < 8) {
    return 'Usa al menos 8 caracteres';
  }
  if (!RegExp(r'[A-Z]').hasMatch(valor)) {
    return 'Agrega al menos una mayúscula';
  }
  if (!RegExp(r'[a-z]').hasMatch(valor)) {
    return 'Agrega al menos una minúscula';
  }
  if (!RegExp(r'[0-9]').hasMatch(valor)) {
    return 'Agrega al menos un número';
  }
  return null;
}

class _CrearCuentaScreenState extends State<CrearCuentaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _contrasenaController = TextEditingController();
  final _confirmarController = TextEditingController();
  final _confirmarFieldKey = GlobalKey<FormFieldState>();

  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // La contraseña se escribe primero y "Confirmar" después, así que acá
    // alcanza con revalidar "Confirmar" (su propio autovalidate ya cubre
    // cuando se escribe en él) — si cambia la contraseña de arriba después
    // de haber tocado "Confirmar", que se note en el momento, no al tocar
    // "Crear cuenta".
    _contrasenaController.addListener(
      () => _confirmarFieldKey.currentState?.validate(),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _contrasenaController.dispose();
    _confirmarController.dispose();
    super.dispose();
  }

  Future<void> _crearCuenta() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await context.read<AutenticacionService>().crearCuenta(
            email: _emailController.text.trim(),
            contrasena: _contrasenaController.text,
          );
      // El StreamBuilder de SplashScreen decide la pantalla siguiente
      // (Selección de rol) solo — pero primero hay que sacar del medio
      // esta pantalla, que quedó apilada arriba de Splash con `push`.
      // Si no, el cambio de Splash queda tapado por esta.
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AutenticacionExcepcion catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PantallaAcceso(
      encabezado: const EncabezadoAcceso(
        titulo: 'Crea tu cuenta',
        subtitulo: 'Con esto entras a la app — después eliges tu equipo.',
        icono: Icon(Icons.person_add_alt_1_outlined, color: Colors.white, size: 26),
      ),
      tarjeta: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CampoAccesoConIcono(
              controller: _emailController,
              hint: 'Correo',
              icono: Icons.mail_outline,
              enabled: !_enviando,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              validator: (valor) =>
                  (valor == null || !valor.contains('@')) ? 'Ingresa un correo válido' : null,
            ),
            const SizedBox(height: 14),
            CampoAccesoConIcono(
              controller: _contrasenaController,
              hint: 'Contraseña',
              icono: Icons.lock_outline,
              esContrasena: true,
              enabled: !_enviando,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              validator: _validarContrasenaFuerte,
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Mínimo 8 caracteres, con mayúscula, minúscula y número',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            CampoAccesoConIcono(
              fieldKey: _confirmarFieldKey,
              controller: _confirmarController,
              hint: 'Confirmar contraseña',
              icono: Icons.lock_outline,
              esContrasena: true,
              enabled: !_enviando,
              textInputAction: TextInputAction.done,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (valor) =>
                  valor != _contrasenaController.text ? 'Las contraseñas no coinciden' : null,
              onFieldSubmitted: (_) => _crearCuenta(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: tema.colorScheme.error)),
            ],
            const SizedBox(height: 18),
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
                  onPressed: _enviando ? null : _crearCuenta,
                  child: _enviando
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                        )
                      : const Text('Crear cuenta'),
                ),
              ),
            ),
          ],
        ),
      ),
      pie: TextButton(
        onPressed: _enviando
            ? null
            : () => Navigator.of(context).pushReplacement(rutaAcceso(const LoginCorreoScreen())),
        child: const Text('¿Ya tienes cuenta? Inicia sesión'),
      ),
    );
  }
}
