import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/screens/acceso/login_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/widgets/estilo/franja_ondas.dart';
import 'package:app_alabanzas/widgets/estilo/tarjeta_flotante.dart';
import 'package:app_alabanzas/widgets/toast_unisono.dart';

class RecuperarContrasenaScreen extends StatefulWidget {
  const RecuperarContrasenaScreen({super.key});

  @override
  State<RecuperarContrasenaScreen> createState() => _RecuperarContrasenaScreenState();
}

class _RecuperarContrasenaScreenState extends State<RecuperarContrasenaScreen> {
  final _emailController = TextEditingController();

  bool _enviando = false;
  bool _enviado = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final email = _emailController.text.trim();
    if (!email.contains('@') || email.split('@').last.isEmpty) {
      setState(() => _error = 'Ingresa un correo válido');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await context.read<AutenticacionService>().recuperarContrasena(email: email);
      setState(() => _enviado = true);
    } on AutenticacionExcepcion catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _enviado
          ? _PantallaCorreoEnviado(key: const ValueKey('enviado'), correo: _emailController.text.trim())
          : _PantallaFormulario(
              key: const ValueKey('formulario'),
              controller: _emailController,
              enviando: _enviando,
              error: _error,
              onEnviar: _enviar,
            ),
    );
  }
}

class _PantallaFormulario extends StatelessWidget {
  const _PantallaFormulario({
    super.key,
    required this.controller,
    required this.enviando,
    required this.error,
    required this.onEnviar,
  });

  final TextEditingController controller;
  final bool enviando;
  final String? error;
  final VoidCallback onEnviar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PantallaAcceso(
      encabezado: const EncabezadoAcceso(
        titulo: 'Recuperar contraseña',
        subtitulo: 'Te mandamos un enlace para elegir una contraseña nueva.',
        icono: Icon(Icons.lock_reset_outlined, color: Colors.white, size: 26),
      ),
      tarjeta: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CampoAccesoConIcono(
            controller: controller,
            hint: 'Correo',
            icono: Icons.mail_outline,
            enabled: !enviando,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onEnviar(),
            error: error,
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: enviando ? null : onEnviar,
              child: enviando
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                    )
                  : const Text('Enviar instrucciones'),
            ),
          ),
        ],
      ),
      pie: TextButton(
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text('Iniciar sesión', style: TextStyle(color: tema.colorScheme.primary)),
      ),
    );
  }
}

class _PantallaCorreoEnviado extends StatefulWidget {
  const _PantallaCorreoEnviado({super.key, required this.correo});

  final String correo;

  @override
  State<_PantallaCorreoEnviado> createState() => _PantallaCorreoEnviadoState();
}

class _PantallaCorreoEnviadoState extends State<_PantallaCorreoEnviado> {
  static const _segundosEspera = 45;
  int _segundosRestantes = _segundosEspera;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _iniciarCuentaRegresiva();
  }

  void _iniciarCuentaRegresiva() {
    _timer?.cancel();
    setState(() => _segundosRestantes = _segundosEspera);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (_segundosRestantes <= 1) {
          _segundosRestantes = 0;
          timer.cancel();
        } else {
          _segundosRestantes--;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _abrirCorreo() async {
    final uri = Uri(scheme: 'mailto');
    final abierto = await launchUrl(uri);
    if (!abierto && mounted) {
      mostrarToast(context, 'No se pudo abrir una app de correo en este celular.');
    }
  }

  Future<void> _reenviar() async {
    if (_segundosRestantes > 0) return;
    try {
      await context.read<AutenticacionService>().recuperarContrasena(email: widget.correo);
      if (!mounted) return;
      mostrarToast(context, 'Te mandamos el correo de nuevo.', tipo: TipoToast.exito);
      _iniciarCuentaRegresiva();
    } on AutenticacionExcepcion catch (e) {
      if (mounted) mostrarToast(context, e.mensaje, tipo: TipoToast.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: 430,
                child: FranjaOndas(
                  alto: 430,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 50),
                      child: Column(
                        children: [
                          const _SobreConAnillos(),
                          const SizedBox(height: 28),
                          const Text(
                            'Revisa tu correo',
                            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              'Te mandamos un enlace a ${widget.correo} para elegir una '
                              'contraseña nueva.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15, color: colorSubtituloAcceso),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, -34),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: TarjetaFlotante(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _PasoNumerado(1, 'Abre el correo de Unísono y toca el enlace'),
                        SizedBox(height: 12),
                        _PasoNumerado(2, 'Elige una contraseña nueva'),
                        SizedBox(height: 12),
                        _PasoNumerado(3, 'Vuelve aquí y entra con ella'),
                        SizedBox(height: 14),
                        Divider(height: 1),
                        SizedBox(height: 12),
                        Text('¿No llega? Mira en Spam o Promociones.'),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: _abrirCorreo,
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('Abrir mi correo'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _segundosRestantes > 0 ? null : _reenviar,
                        child: Text(
                          _segundosRestantes > 0
                              ? 'Reenviar en 0:${_segundosRestantes.toString().padLeft(2, '0')}'
                              : 'Reenviar',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => Navigator.of(context)
                          .pushAndRemoveUntil(rutaAcceso(const LoginScreen()), (route) => route.isFirst),
                      child: const Text('Iniciar sesión'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasoNumerado extends StatelessWidget {
  const _PasoNumerado(this.numero, this.texto);
  final int numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.primary.withValues(alpha: .12), shape: BoxShape.circle),
          child: Text(
            '$numero',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c.primary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(texto, style: const TextStyle(fontSize: 14, height: 1.3))),
      ],
    );
  }
}

/// Sobre blanco que flota ±6 px, con dos anillos saliendo hacia afuera y
/// un ✓ verde superpuesto — el ícono de "correo enviado".
class _SobreConAnillos extends StatefulWidget {
  const _SobreConAnillos();

  @override
  State<_SobreConAnillos> createState() => _SobreConAnillosState();
}

class _SobreConAnillosState extends State<_SobreConAnillos> with SingleTickerProviderStateMixin {
  late final _controlador = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  bool get _animar => !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animar && !_controlador.isAnimating) {
      _controlador.repeat();
    } else if (!_animar && _controlador.isAnimating) {
      _controlador.stop();
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  Widget _anillo(double desfase) {
    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) {
        final t = _animar ? (_controlador.value + desfase) % 1.0 : 0.0;
        return Container(
          width: 90 + t * 50,
          height: 90 + t * 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: (1 - t) * .5)),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, child) {
        final dy = _animar ? 6 * math.sin(2 * math.pi * _controlador.value) : 0.0;
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: SizedBox(
        width: 140,
        height: 140,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _anillo(0),
            _anillo(.5),
            Container(
              width: 90,
              height: 90,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 16)],
              ),
              child: const Icon(Icons.mail_outline, size: 36, color: Color(0xFF2F6FED)),
            ),
            const Positioned(
              right: 18,
              bottom: 18,
              child: CircleAvatar(
                radius: 13,
                backgroundColor: Color(0xFF2BB673),
                child: Icon(Icons.check, size: 16, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
