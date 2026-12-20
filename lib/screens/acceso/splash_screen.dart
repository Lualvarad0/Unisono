import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/screens/acceso/codigo_invitacion_screen.dart';
import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/screens/acceso/crear_cuenta_screen.dart';
import 'package:app_alabanzas/screens/acceso/login_screen.dart';
import 'package:app_alabanzas/screens/acceso/resolver_equipo_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/widgets/estilo/ecualizador_animado.dart';
import 'package:app_alabanzas/widgets/estilo/franja_ondas.dart';
import 'package:app_alabanzas/widgets/estilo/punto_en_vivo.dart';

/// Splash + Bienvenida (pantallas 1/4d del prototipo) en una sola: mientras
/// `AutenticacionService.estadoDeSesion` resuelve si hay sesión activa,
/// esto es lo primero que ve cualquiera al abrir la app. Sin sesión ->
/// Bienvenida con Login/Crear cuenta/Tengo una invitación. Con sesión ->
/// `ResolverEquipoScreen`, que decide sola si hace falta crear/unirse a un
/// equipo o si ya se puede pasar directo.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final autenticacion = context.read<AutenticacionService>();
    return StreamBuilder<Object?>(
      stream: autenticacion.estadoDeSesion,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _Cargando();
        }
        if (snapshot.data != null) {
          return const ResolverEquipoScreen();
        }
        return const _Bienvenida();
      },
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) {
    return const AparicionDemorada(
      child: CargandoAccesoScreen(
        pasos: [PasoCarga('Verificando tu cuenta', EstadoPasoCarga.activo)],
      ),
    );
  }
}

class _Bienvenida extends StatelessWidget {
  const _Bienvenida();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Column(
        children: [
          _FranjaBienvenida(),
          Expanded(child: _HojaBienvenida()),
        ],
      ),
    );
  }
}

/// Área superior de 540 de alto: degradado + ondas + fichas de acordes
/// flotantes + logo vivo + tarjeta de letra — todo dentro de un
/// `RepaintBoundary` porque las fichas y el resaltado animan seguido.
class _FranjaBienvenida extends StatelessWidget {
  const _FranjaBienvenida();

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: SizedBox(
        height: 540,
        child: FranjaOndas(
          alto: 540,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: _LineasMediaAltura()),
              _FichaAcorde(texto: 'G', left: 30, top: 54, periodo: Duration(milliseconds: 4200)),
              _FichaAcorde(
                  texto: 'D/F♯', right: 36, top: 30, periodo: Duration(milliseconds: 4700)),
              _FichaAcorde(
                  texto: 'Em', left: 18, top: 210, periodo: Duration(milliseconds: 4400)),
              _FichaAcorde(
                  texto: 'C', right: 24, top: 190, periodo: Duration(milliseconds: 5000)),
              Positioned.fill(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Column(
                      children: [
                        Hero(tag: 'logo-unisono', child: _LogoVivoBienvenida()),
                        Spacer(),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 28),
                          child: _TarjetaLetra(),
                        ),
                        SizedBox(height: 28),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoVivoBienvenida extends StatelessWidget {
  const _LogoVivoBienvenida();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .18),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: .28)),
          ),
          child: const EcualizadorAnimado(barras: 5, alto: 26, color: Colors.white),
        ),
        const SizedBox(height: 10),
        const Text(
          'Unísono',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
        ),
      ],
    );
  }
}

/// Dos líneas senoidales extra, tenues, a media altura del área de
/// Bienvenida — a diferencia de las de `FranjaOndas` (pegadas al borde
/// inferior), no deben superponerse con las fichas de acorde: ver
/// posiciones de `_FichaAcorde` arriba.
class _LineasMediaAltura extends StatefulWidget {
  const _LineasMediaAltura();

  @override
  State<_LineasMediaAltura> createState() => _LineasMediaAlturaState();
}

class _LineasMediaAlturaState extends State<_LineasMediaAltura> with SingleTickerProviderStateMixin {
  late final _controlador =
      AnimationController(vsync: this, duration: const Duration(seconds: 90))..repeat();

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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) =>
          CustomPaint(painter: _LineasMediaAlturaPainter(_animar ? _controlador.value : 0)),
    );
  }
}

class _LineasMediaAlturaPainter extends CustomPainter {
  const _LineasMediaAlturaPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    void onda(double periodoSegundos, double opacidad, double amplitud, double baseY) {
      final ciclos = 90 / periodoSegundos;
      final fase = t * ciclos * 2 * math.pi;
      final trazo = Paint()
        ..color = Colors.white.withValues(alpha: opacidad)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      final camino = Path();
      for (var x = 0.0; x <= size.width; x += 5) {
        final y = baseY + amplitud * math.sin(2 * math.pi * x / size.width * 1.6 + fase);
        if (x == 0) {
          camino.moveTo(x, y);
        } else {
          camino.lineTo(x, y);
        }
      }
      canvas.drawPath(camino, trazo);
    }

    onda(13, .1, 7, size.height * .46);
    onda(17, .06, 9, size.height * .52);
  }

  @override
  bool shouldRepaint(covariant _LineasMediaAlturaPainter old) => old.t != t;
}

/// Ficha de acorde (`G`, `D/F♯`...) que flota ±10 px en Y, desfasada
/// según [periodo] — ninguna cae sobre las ondas del fondo.
class _FichaAcorde extends StatefulWidget {
  const _FichaAcorde({
    required this.texto,
    this.left,
    this.right,
    required this.top,
    required this.periodo,
  });

  final String texto;
  final double? left;
  final double? right;
  final double top;
  final Duration periodo;

  @override
  State<_FichaAcorde> createState() => _FichaAcordeState();
}

class _FichaAcordeState extends State<_FichaAcorde> with SingleTickerProviderStateMixin {
  late final _controlador = AnimationController(vsync: this, duration: widget.periodo);

  bool get _animar => !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animar && !_controlador.isAnimating) {
      _controlador.repeat(reverse: true);
    } else if (!_animar && _controlador.isAnimating) {
      _controlador.stop();
    }
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: widget.left,
      right: widget.right,
      top: widget.top,
      child: AnimatedBuilder(
        animation: _controlador,
        builder: (context, child) {
          final dy = _animar ? (_controlador.value * 20 - 10) : 0.0;
          return Transform.translate(offset: Offset(0, dy), child: child);
        },
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF3466DC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: .32)),
          ),
          child: Text(
            widget.texto,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _LineaLetra {
  const _LineaLetra(this.acorde, this.texto);
  final String acorde;
  final String texto;
}

const _letraDemo = [
  _LineaLetra('G', 'Cantamos al Señor'),
  _LineaLetra('D/F♯', 'con todo el corazón'),
  _LineaLetra('Em', 'todos en un mismo son'),
];

/// Tarjeta translúcida con "CORO · TONO G" y 3 líneas de letra+acorde,
/// resaltando una distinta cada 2 s.
class _TarjetaLetra extends StatefulWidget {
  const _TarjetaLetra();

  @override
  State<_TarjetaLetra> createState() => _TarjetaLetraState();
}

class _TarjetaLetraState extends State<_TarjetaLetra> {
  Timer? _timer;
  int _resaltada = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (!MediaQuery.disableAnimationsOf(context)) {
      _timer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (mounted) setState(() => _resaltada = (_resaltada + 1) % _letraDemo.length);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1E5A).withValues(alpha: .28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CORO · TONO G',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: .8,
              color: colorSubtituloAcceso,
            ),
          ),
          const SizedBox(height: 10),
          for (final (indice, linea) in _letraDemo.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Opacity(
                opacity: indice == _resaltada ? 1 : .55,
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        linea.acorde,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFBFD3FF),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        linea.texto,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              const PuntoEnVivo(tamano: 7),
              const SizedBox(width: 6),
              Text(
                '6 integrantes en sintonía',
                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: .85)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Hoja inferior, del color de fondo del tema, con radio superior 30 —
/// título, subtítulo y las tres acciones de arranque.
class _HojaBienvenida extends StatelessWidget {
  const _HojaBienvenida();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _PuntoPagina(activo: true),
                SizedBox(width: 6),
                _PuntoPagina(activo: false),
                SizedBox(width: 6),
                _PuntoPagina(activo: false),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Todo tu grupo, al unísono.',
              textAlign: TextAlign.center,
              style: tema.textTheme.headlineMedium
                  ?.copyWith(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              'Letras y acordes que avanzan juntos en el celular de cada '
              'uno, incluso sin internet.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context)
                    .push(rutaAcceso(const CodigoInvitacionScreen())),
                icon: const Icon(Icons.confirmation_number_outlined),
                label: const Text('Tengo una invitación'),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).push(rutaAcceso(const LoginScreen())),
                  child: const Text('Ya tengo cuenta'),
                ),
                TextButton(
                  onPressed: () async {
                    await context.read<PreferenciasService>().marcarIntencionCrearEquipo();
                    if (!context.mounted) return;
                    Navigator.of(context).push(rutaAcceso(const CrearCuentaScreen()));
                  },
                  child: const Text('Crear equipo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PuntoPagina extends StatelessWidget {
  const _PuntoPagina({required this.activo});
  final bool activo;

  @override
  Widget build(BuildContext context) {
    final color = activo
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outlineVariant;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: activo ? 20 : 6,
      height: 6,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
    );
  }
}
