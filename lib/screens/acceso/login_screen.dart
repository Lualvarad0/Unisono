import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/screens/acceso/codigo_invitacion_screen.dart';
import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/screens/acceso/login_correo_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/widgets/estilo/ecualizador_animado.dart';

/// Elegir cómo entrar — Google o correo/contraseña — antes de pedir el
/// dato concreto (ver `LoginCorreoScreen`, pantalla separada). Si hay un
/// código de invitación pendiente (`PreferenciasService`), el subtítulo
/// lo deja claro: entrar o crear cuenta es, acá, el paso para unirse al
/// equipo que ese código señala.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _enviandoGoogle = false;
  String? _error;

  Future<void> _iniciarSesionConGoogle() async {
    setState(() {
      _enviandoGoogle = true;
      _error = null;
    });
    try {
      final entro = await context.read<AutenticacionService>().iniciarSesionConGoogle();
      if (!entro || !mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on AutenticacionExcepcion catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviandoGoogle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final codigoPendiente = context.watch<PreferenciasService>().codigoInvitacionPendiente != null;
    final tema = Theme.of(context);
    return PantallaAcceso(
      encabezado: EncabezadoAcceso(
        titulo: 'Hola de nuevo',
        subtitulo: codigoPendiente
            ? 'Entra o crea tu cuenta para unirte al equipo.'
            : 'Elige cómo entraste la primera vez.',
        icono: const EcualizadorAnimado(barras: 4, alto: 22, color: Colors.white),
      ),
      tarjeta: Column(
        children: [
          OpcionAcceso(
            destacada: true,
            colorFondoIcono: Colors.white,
            icono: const Icon(Icons.g_mobiledata, color: Color(0xFF4285F4), size: 30),
            titulo: _enviandoGoogle ? 'Entrando…' : 'Continuar con Google',
            subtitulo: 'La cuenta de tu celular Android',
            onTap: _enviandoGoogle ? () {} : _iniciarSesionConGoogle,
          ),
          const Divider(height: 1),
          OpcionAcceso(
            icono: const Icon(Icons.mail_outline),
            titulo: 'Correo y contraseña',
            onTap: () => Navigator.of(context).push(rutaAcceso(const LoginCorreoScreen())),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: tema.colorScheme.error)),
          ],
        ],
      ),
      debajo: [
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tema.colorScheme.primary.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            '¿No sabes cuál es tu correo? Tu Android ya tiene una cuenta de '
            'Google, la del Play Store. Toca Continuar con Google y elígela.',
            style: TextStyle(fontSize: 13, color: tema.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
      pie: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(rutaAcceso(const CodigoInvitacionScreen())),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: tema.colorScheme.outline),
          ),
          child: Text.rich(
            TextSpan(
              style: TextStyle(fontSize: 13, color: tema.colorScheme.onSurfaceVariant),
              children: [
                const TextSpan(text: '¿Primera vez? Entra con tu invitación · '),
                TextSpan(
                  text: 'Usar código',
                  style: TextStyle(fontWeight: FontWeight.w700, color: tema.colorScheme.primary),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
