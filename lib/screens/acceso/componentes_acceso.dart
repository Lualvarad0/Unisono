import 'dart:async';

import 'package:flutter/material.dart';

import 'package:app_alabanzas/widgets/error_campo.dart';
import 'package:app_alabanzas/widgets/estilo/ecualizador_animado.dart';
import 'package:app_alabanzas/widgets/estilo/franja_ondas.dart';
import 'package:app_alabanzas/widgets/estilo/tarjeta_flotante.dart';

/// Texto secundario sobre el degradado de Acceso — nunca blanco con
/// opacidad (no llega al contraste mínimo, ver doc de `FranjaOndas`).
const colorSubtituloAcceso = Color(0xFFE3EBFF);

/// Franja con ondas + botón volver + ícono + título/subtítulo — el
/// encabezado de toda pantalla de Acceso (Bienvenida, Código, Login,
/// Crear cuenta, Recuperar, Elegir equipo). Si [onVolver] es null, la
/// flecha hace `Navigator.maybePop` — pásalo para que equivalga a otra
/// acción, como en "¿A qué equipo te unes?" (ver `elegir_equipo_screen`).
class EncabezadoAcceso extends StatelessWidget {
  const EncabezadoAcceso({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    this.accionDerecha,
    this.mostrarVolver = true,
    this.onVolver,
    this.alto = 270,
  });

  final String titulo;
  final String subtitulo;
  final Widget icono;
  final Widget? accionDerecha;
  final bool mostrarVolver;
  final VoidCallback? onVolver;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return FranjaOndas(
      alto: alto,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                if (mostrarVolver)
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: onVolver ?? () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                  )
                else
                  const SizedBox(width: 44, height: 44),
                const Spacer(),
                if (accionDerecha != null) accionDerecha!,
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: .28)),
            ),
            child: icono,
          ),
          const SizedBox(height: 14),
          Text(
            titulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            subtitulo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 15, color: colorSubtituloAcceso),
          ),
        ],
      ),
    );
  }
}

/// Encabezado con franja + tarjeta flotante montada [montaje] px encima,
/// más contenido debajo y un pie pegado abajo de la pantalla — el molde
/// de toda pantalla de Acceso. `SingleChildScrollView` + `ConstrainedBox`
/// para que el teclado nunca la desborde.
class PantallaAcceso extends StatelessWidget {
  const PantallaAcceso({
    super.key,
    required this.encabezado,
    required this.tarjeta,
    this.debajo = const [],
    this.pie,
  });

  final EncabezadoAcceso encabezado;
  final Widget tarjeta;
  final List<Widget> debajo;
  final Widget? pie;

  static const montaje = 34.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(top: 0, left: 0, right: 0, child: encabezado),
                        Padding(
                          padding: EdgeInsets.only(
                            top: encabezado.alto - montaje,
                            left: 20,
                            right: 20,
                            bottom: 24,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TarjetaFlotante(child: tarjeta),
                              ...debajo,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (pie != null)
              Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: pie),
          ],
        ),
      ),
    );
  }
}

/// Fila de opción dentro de una `TarjetaFlotante` — "Tengo un código",
/// "Continuar con Google", etc. `destacada` la resalta con el color
/// primario en vez del fondo suave.
class OpcionAcceso extends StatelessWidget {
  const OpcionAcceso({
    super.key,
    required this.icono,
    required this.titulo,
    this.subtitulo,
    this.destacada = false,
    this.colorFondoIcono,
    required this.onTap,
  });

  final Widget icono;
  final String titulo;
  final String? subtitulo;
  final bool destacada;

  /// Para casos como "Continuar con Google", cuyo ícono va siempre sobre
  /// blanco — nunca sobre el fondo primario que usaría una opción
  /// destacada normal.
  final Color? colorFondoIcono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final fondoIcono = colorFondoIcono ?? (destacada ? c.primary : c.primary.withValues(alpha: .1));
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        height: 68,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fondoIcono,
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconTheme(
                data: IconThemeData(
                  color: colorFondoIcono != null ? null : (destacada ? Colors.white : c.primary),
                ),
                child: icono,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  if (subtitulo != null)
                    Text(
                      subtitulo!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: c.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Transición compartida por toda navegación de Acceso: la pantalla
/// nueva entra desde la derecha con fundido, la anterior sale hacia la
/// izquierda con fundido — y a la inversa al volver. Sin movimiento si
/// "reducir animaciones" está activo.
Route<T> rutaAcceso<T>(Widget pantalla) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) => pantalla,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final entrada = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      final salida = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
      return AnimatedBuilder(
        animation: Listenable.merge([entrada, salida]),
        child: child,
        builder: (context, hijo) => Opacity(
          opacity: (entrada.value - salida.value).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(30 * (1 - entrada.value) - 30 * salida.value, 0),
            child: hijo,
          ),
        ),
      );
    },
  );
}

/// Campo de texto con ícono a la izquierda para Login/Crear
/// cuenta/Recuperar — distinto de `CampoAuth` (píldora, sin ícono):
/// radio 14 y borde primario de 2 px al enfocar.
class CampoAccesoConIcono extends StatefulWidget {
  const CampoAccesoConIcono({
    super.key,
    required this.controller,
    required this.hint,
    required this.icono,
    this.esContrasena = false,
    this.keyboardType,
    this.autofillHints,
    this.textInputAction,
    this.validator,
    this.onFieldSubmitted,
    this.enabled = true,
    this.fieldKey,
    this.autovalidateMode,
    this.error,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icono;
  final bool esContrasena;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final bool enabled;
  final Key? fieldKey;
  final AutovalidateMode? autovalidateMode;

  /// Mensaje de error junto al campo — ver `ErrorCampo`. A diferencia de
  /// `validator`, no depende de un `Form`: lo decide quien llama según la
  /// respuesta del servidor (correo mal escrito, contraseña incorrecta).
  final String? error;

  @override
  State<CampoAccesoConIcono> createState() => _CampoAccesoConIconoState();
}

class _CampoAccesoConIconoState extends State<CampoAccesoConIcono> {
  bool _oculto = true;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return TextFormField(
      key: widget.fieldKey,
      controller: widget.controller,
      enabled: widget.enabled,
      keyboardType: widget.keyboardType,
      autofillHints: widget.autofillHints,
      obscureText: widget.esContrasena && _oculto,
      validator: widget.validator,
      autovalidateMode: widget.autovalidateMode,
      onFieldSubmitted: widget.onFieldSubmitted,
      textInputAction: widget.textInputAction,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: Icon(widget.icono),
        filled: true,
        fillColor: tema.colorScheme.surfaceContainerHigh,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        suffixIcon: widget.esContrasena
            ? IconButton(
                icon: Icon(_oculto ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _oculto = !_oculto),
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tema.colorScheme.outline.withValues(alpha: .4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tema.colorScheme.outline.withValues(alpha: .4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tema.colorScheme.primary, width: 2),
        ),
        error: widget.error == null ? null : ErrorCampo(widget.error!),
      ),
    );
  }
}

/// Qué tan lejos va cada paso de la lista de `CargandoAccesoScreen`.
enum EstadoPasoCarga { hecho, activo, pendiente }

class PasoCarga {
  const PasoCarga(this.texto, this.estado);
  final String texto;
  final EstadoPasoCarga estado;
}

/// No muestra [child] hasta que pasen [demora] — para pantallas de carga
/// que no deben aparecer si la espera real fue más corta (parpadeo).
class AparicionDemorada extends StatefulWidget {
  const AparicionDemorada({super.key, required this.child, this.demora = const Duration(milliseconds: 400)});

  final Widget child;
  final Duration demora;

  @override
  State<AparicionDemorada> createState() => _AparicionDemoradaState();
}

class _AparicionDemoradaState extends State<AparicionDemorada> {
  bool _mostrar = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.demora, () {
      if (mounted) setState(() => _mostrar = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _mostrar ? widget.child : const SizedBox.shrink();
}

/// Pantalla de carga de Acceso — degradado y ondas de fondo, logo vivo
/// (`EcualizadorAnimado` con anillos que laten) y una tarjeta con los
/// pasos de lo que falta. Usada por `SplashScreen` mientras resuelve si
/// hay sesión, y por `ResolverEquipoScreen` mientras arma el equipo —
/// envuélvela en `AparicionDemorada` para que no aparezca en una carga
/// de menos de 400 ms.
class CargandoAccesoScreen extends StatelessWidget {
  const CargandoAccesoScreen({
    super.key,
    this.equipo,
    required this.pasos,
  });

  final String? equipo;
  final List<PasoCarga> pasos;

  @override
  Widget build(BuildContext context) {
    final equipo = this.equipo;
    return Scaffold(
      body: FranjaOndas(
        alto: double.infinity,
        radioInferior: 0,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Hero(
                    tag: 'logo-unisono',
                    child: _LogoVivoConAnillos(),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    equipo == null ? 'Afinando todo…' : 'Preparando el repertorio de $equipo',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: 300,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: .2)),
                    ),
                    child: Column(
                      children: [
                        for (final paso in pasos) _FilaPasoCarga(paso),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Solo la primera vez. Después abre al instante.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: colorSubtituloAcceso),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaPasoCarga extends StatelessWidget {
  const _FilaPasoCarga(this.paso);
  final PasoCarga paso;

  @override
  Widget build(BuildContext context) {
    final icono = switch (paso.estado) {
      EstadoPasoCarga.hecho => const Icon(Icons.check_circle, color: Colors.white, size: 20),
      EstadoPasoCarga.activo => const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
        ),
      EstadoPasoCarga.pendiente => Icon(
          Icons.circle_outlined,
          color: Colors.white.withValues(alpha: .5),
          size: 20,
        ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(width: 22, child: Center(child: icono)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              paso.texto,
              style: TextStyle(
                fontSize: 14,
                fontWeight: paso.estado == EstadoPasoCarga.pendiente ? FontWeight.w500 : FontWeight.w700,
                color: paso.estado == EstadoPasoCarga.pendiente
                    ? Colors.white.withValues(alpha: .6)
                    : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `EcualizadorAnimado` en un cuadro de 96, radio 30, con dos anillos que
/// laten desfasados cada 2.4 s — el "logo vivo" de `CargandoAccesoScreen`.
class _LogoVivoConAnillos extends StatefulWidget {
  const _LogoVivoConAnillos();

  @override
  State<_LogoVivoConAnillos> createState() => _LogoVivoConAnillosState();
}

class _LogoVivoConAnillosState extends State<_LogoVivoConAnillos> with SingleTickerProviderStateMixin {
  late final _controlador =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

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
          width: 96 + t * 40,
          height: 96 + t * 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: (1 - t) * .4)),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _anillo(0),
          _anillo(.5),
          Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .18),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white.withValues(alpha: .28)),
            ),
            child: EcualizadorAnimado(barras: 5, alto: 34, color: Colors.white, animar: _animar),
          ),
        ],
      ),
    );
  }
}
