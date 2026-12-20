import 'package:app_alabanzas/widgets/toast_unisono.dart';
import 'package:app_alabanzas/widgets/error_campo.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/repositories/equipo_repository.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/repositories/usuario_equipo_repository.dart';
import 'package:app_alabanzas/screens/acceso/componentes_acceso.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';

/// Primera vez que esta cuenta entra y todavía no está vinculada a
/// ningún equipo (no existe `usuarioEquipo/{uid}`) — ver
/// `ResolverEquipoScreen`, que es quien decide mostrar esto. Acá se
/// elige entre armar un equipo nuevo (queda como líder) o sumarse a uno
/// que ya existe con el código de 6 caracteres que comparte cualquier
/// integrante desde "Mi equipo" — o que ya trae alguien que llegó por
/// "Tengo una invitación" (`CodigoInvitacionScreen`), caso en el que esta
/// pantalla abre directo en modo unirse y se verifica sola.
class ElegirEquipoScreen extends StatefulWidget {
  const ElegirEquipoScreen({super.key, required this.onListo});

  /// Se llama una vez que la cuenta ya quedó vinculada a un equipo —
  /// `ResolverEquipoScreen` vuelve a resolver y sigue para adelante.
  final VoidCallback onListo;

  @override
  State<ElegirEquipoScreen> createState() => _ElegirEquipoScreenState();
}

enum _Modo { elegir, crear, unirse }

class _ElegirEquipoScreenState extends State<ElegirEquipoScreen> {
  late _Modo _modo;
  String? _codigoPendiente;

  @override
  void initState() {
    super.initState();
    final preferencias = context.read<PreferenciasService>();
    _codigoPendiente = preferencias.codigoInvitacionPendiente;
    if (_codigoPendiente != null) {
      _modo = _Modo.unirse;
    } else if (preferencias.intencionCrearEquipoPendiente) {
      _modo = _Modo.crear;
    } else {
      _modo = _Modo.elegir;
    }
  }

  Future<void> _usarOtraCuenta() async {
    final autenticacion = context.read<AutenticacionService>();
    final correo = autenticacion.usuarioActual?.email ?? '';
    final confirmado = await confirmar(
      context,
      titulo: '¿Usar otra cuenta?',
      mensaje: 'Vas a salir de $correo.',
      textoConfirmar: 'Usar otra cuenta',
      icono: Icons.logout,
    );
    if (confirmado) {
      await autenticacion.cerrarSesion();
    }
  }

  void _irAModo(_Modo modo) => setState(() => _modo = modo);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_modo == _Modo.elegir) {
          _usarOtraCuenta();
        } else {
          _irAModo(_Modo.elegir);
        }
      },
      child: switch (_modo) {
        _Modo.elegir => _PantallaElegir(
            onCrear: () => _irAModo(_Modo.crear),
            onUnirse: () => _irAModo(_Modo.unirse),
            onUsarOtraCuenta: _usarOtraCuenta,
          ),
        _Modo.crear => _FormularioCrear(
            onListo: widget.onListo,
            onVolver: () => _irAModo(_Modo.elegir),
          ),
        _Modo.unirse => _FormularioUnirse(
            onListo: widget.onListo,
            onVolver: () => _irAModo(_Modo.elegir),
            codigoInicial: _codigoPendiente,
          ),
      },
    );
  }
}

class _PantallaElegir extends StatelessWidget {
  const _PantallaElegir({
    required this.onCrear,
    required this.onUnirse,
    required this.onUsarOtraCuenta,
  });

  final VoidCallback onCrear;
  final VoidCallback onUnirse;
  final VoidCallback onUsarOtraCuenta;

  @override
  Widget build(BuildContext context) {
    final correo = context.watch<AutenticacionService>().usuarioActual?.email ?? '';
    final tema = Theme.of(context);
    return PantallaAcceso(
      encabezado: EncabezadoAcceso(
        titulo: '¿A qué equipo te unes?',
        subtitulo: 'Tu cuenta ya está lista. Falta entrar a tu grupo de alabanza.',
        icono: const Icon(Icons.church_outlined, color: Colors.white, size: 26),
        onVolver: onUsarOtraCuenta,
        accionDerecha: _PastillaCuenta(correo: correo),
      ),
      tarjeta: Column(
        children: [
          OpcionAcceso(
            destacada: true,
            icono: const Icon(Icons.vpn_key_outlined),
            titulo: 'Tengo un código',
            subtitulo: 'Para unirte a un equipo que ya existe',
            onTap: onUnirse,
          ),
          const Divider(height: 1),
          OpcionAcceso(
            icono: const Icon(Icons.add_circle_outline),
            titulo: 'Crear un equipo nuevo',
            subtitulo: 'Quedas como líder',
            onTap: onCrear,
          ),
        ],
      ),
      pie: Column(
        children: [
          Text(
            '¿Entraste con la cuenta equivocada?',
            style: TextStyle(fontSize: 13, color: tema.colorScheme.onSurfaceVariant),
          ),
          TextButton(onPressed: onUsarOtraCuenta, child: const Text('Usar otra cuenta')),
        ],
      ),
    );
  }
}

class _PastillaCuenta extends StatelessWidget {
  const _PastillaCuenta({required this.correo});
  final String correo;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 160),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.white.withValues(alpha: .3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                correo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormularioCrear extends StatefulWidget {
  const _FormularioCrear({required this.onListo, required this.onVolver});

  final VoidCallback onListo;
  final VoidCallback onVolver;

  @override
  State<_FormularioCrear> createState() => _FormularioCrearState();
}

class _FormularioCrearState extends State<_FormularioCrear> {
  final _nombreEquipoController = ControlCampo();
  final _tuNombreController = ControlCampo();
  bool _creando = false;

  @override
  void dispose() {
    _nombreEquipoController.dispose();
    _tuNombreController.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    final nombreEquipo = _nombreEquipoController.text.trim();
    final tuNombre = _tuNombreController.text.trim();
    if (nombreEquipo.isEmpty || tuNombre.isEmpty) {
      if (nombreEquipo.isEmpty) {
        _nombreEquipoController.marcar(
            'Completa el nombre del equipo y el tuyo', () => setState(() {}));
      } else {
        _tuNombreController.marcar(
            'Completa el nombre del equipo y el tuyo', () => setState(() {}));
      }
      return;
    }
    setState(() => _creando = true);
    final uid = context.read<AutenticacionService>().usuarioActual!.uid;
    final equipoRepositorio = context.read<EquipoRepository>();
    final usuarioEquipoRepositorio = context.read<UsuarioEquipoRepository>();

    try {
      final codigo = await equipoRepositorio.generarCodigoUnico();
      final equipoId = await equipoRepositorio.crear(
        Equipo(id: '', nombre: nombreEquipo, codigo: codigo, creadoPorUid: uid),
      );
      final miembroId = await MiembroRepository(equipoId: equipoId).crear(
        Miembro(id: '', nombre: tuNombre, roles: const [RolMiembro.lider], uid: uid),
      );
      await usuarioEquipoRepositorio.vincular(
        uid: uid,
        equipoId: equipoId,
        miembroId: miembroId,
      );
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _creando = false);
      final mensaje = e.code == 'resource-exhausted'
          ? 'Demasiados intentos — espera un momento y prueba de nuevo.'
          : 'No se pudo crear el equipo — revisa tu conexión y prueba de nuevo.';
      mostrarToast(context, mensaje, tipo: TipoToast.error, textoAccion: 'Reintentar',
          onAccion: () {
        if (mounted) _crear();
      });
      return;
    }
    if (!mounted) return;
    await context.read<PreferenciasService>().borrarIntencionCrearEquipo();
    if (!mounted) return;
    widget.onListo();
  }

  @override
  Widget build(BuildContext context) {
    return PantallaAcceso(
      encabezado: EncabezadoAcceso(
        titulo: 'Crear equipo',
        subtitulo: 'Vas a quedar como líder — invita al resto con el código que se genera acá.',
        icono: const Icon(Icons.add_circle_outline, color: Colors.white, size: 26),
        onVolver: widget.onVolver,
      ),
      tarjeta: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            focusNode: _nombreEquipoController.foco,
            controller: _nombreEquipoController,
            autofocus: true,
            enabled: !_creando,
            decoration: _nombreEquipoController.decorar(const InputDecoration(
              labelText: 'Nombre del equipo',
              hintText: 'Ej. Alabanza Iglesia Central',
            )),
          ),
          const SizedBox(height: 16),
          TextField(
            focusNode: _tuNombreController.foco,
            controller: _tuNombreController,
            enabled: !_creando,
            decoration: _tuNombreController.decorar(const InputDecoration(labelText: 'Tu nombre')),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: _creando ? null : _crear,
              child: _creando
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                    )
                  : const Text('Crear equipo'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormularioUnirse extends StatefulWidget {
  const _FormularioUnirse({
    required this.onListo,
    required this.onVolver,
    this.codigoInicial,
  });

  final VoidCallback onListo;
  final VoidCallback onVolver;
  final String? codigoInicial;

  @override
  State<_FormularioUnirse> createState() => _FormularioUnirseState();
}

class _FormularioUnirseState extends State<_FormularioUnirse> {
  final _codigoController = ControlCampo();
  final _tuNombreController = ControlCampo();
  bool _verificando = false;
  bool _confirmando = false;
  bool _soyNuevo = false;
  Equipo? _equipo;
  List<Miembro> _sinReclamar = const [];

  @override
  void initState() {
    super.initState();
    final codigoInicial = widget.codigoInicial;
    if (codigoInicial != null) {
      _codigoController.text = codigoInicial;
      _verificarCodigo();
    }
    _codigoController.addListener(_borrarPendienteSiCambia);
  }

  void _borrarPendienteSiCambia() {
    if (widget.codigoInicial != null && _codigoController.text.trim() != widget.codigoInicial) {
      context.read<PreferenciasService>().borrarCodigoInvitacionPendiente();
    }
  }

  @override
  void dispose() {
    _codigoController.removeListener(_borrarPendienteSiCambia);
    _codigoController.dispose();
    _tuNombreController.dispose();
    super.dispose();
  }

  Future<void> _verificarCodigo() async {
    final codigo = _codigoController.text.trim();
    if (codigo.isEmpty) {
      _codigoController.marcar('Falta el código del equipo', () => setState(() {}));
      return;
    }
    setState(() => _verificando = true);
    Equipo? equipo;
    try {
      equipo = await context.read<EquipoRepository>().buscarPorCodigo(codigo);
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _verificando = false);
      final mensaje = e.code == 'resource-exhausted'
          ? 'Demasiados intentos — espera un momento y prueba de nuevo.'
          : 'No se pudo verificar el código — revisa tu conexión y prueba de nuevo.';
      mostrarToast(context, mensaje, tipo: TipoToast.error, textoAccion: 'Reintentar',
          onAccion: () {
        if (mounted) _verificarCodigo();
      });
      return;
    }
    if (!mounted) return;
    if (equipo == null) {
      setState(() => _verificando = false);
      _codigoController.marcar('Ese código no corresponde a ningún equipo', () => setState(() {}));
      return;
    }
    final sinReclamar = await MiembroRepository(equipoId: equipo.id).fetchSinReclamar();
    if (!mounted) return;
    setState(() {
      _equipo = equipo;
      _sinReclamar = sinReclamar;
      _verificando = false;
    });
  }

  Future<void> _vincularYListo({required String equipoId, required String miembroId}) async {
    final uid = context.read<AutenticacionService>().usuarioActual!.uid;
    await context.read<UsuarioEquipoRepository>().vincular(
          uid: uid,
          equipoId: equipoId,
          miembroId: miembroId,
        );
    if (!mounted) return;
    await context.read<PreferenciasService>().borrarCodigoInvitacionPendiente();
    if (!mounted) return;
    widget.onListo();
  }

  Future<void> _elegir(Miembro miembro) async {
    setState(() => _confirmando = true);
    final uid = context.read<AutenticacionService>().usuarioActual!.uid;
    await MiembroRepository(equipoId: _equipo!.id)
        .actualizar(miembro.id, miembro.copyWith(uid: uid));
    await _vincularYListo(equipoId: _equipo!.id, miembroId: miembro.id);
  }

  Future<void> _confirmarNuevo() async {
    final nombre = _tuNombreController.text.trim();
    if (nombre.isEmpty) {
      _tuNombreController.marcar('Falta tu nombre', () => setState(() {}));
      return;
    }
    setState(() => _confirmando = true);
    final uid = context.read<AutenticacionService>().usuarioActual!.uid;
    final miembroId = await MiembroRepository(equipoId: _equipo!.id).crear(
      Miembro(id: '', nombre: nombre, roles: const [RolMiembro.musico], uid: uid),
    );
    await _vincularYListo(equipoId: _equipo!.id, miembroId: miembroId);
  }

  @override
  Widget build(BuildContext context) {
    final equipo = _equipo;
    final encabezado = EncabezadoAcceso(
      titulo: equipo == null ? 'Unirme a un equipo' : equipo.nombre,
      subtitulo: equipo == null
          ? 'Pide el código de 6 caracteres — está en "Mi equipo".'
          : 'Elige quién eres dentro de este equipo.',
      icono: const Icon(Icons.groups_outlined, color: Colors.white, size: 26),
      onVolver: widget.onVolver,
    );

    if (equipo == null) {
      return PantallaAcceso(
        encabezado: encabezado,
        tarjeta: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              focusNode: _codigoController.foco,
              controller: _codigoController,
              autofocus: widget.codigoInicial == null,
              enabled: !_verificando,
              textCapitalization: TextCapitalization.characters,
              decoration: _codigoController.decorar(const InputDecoration(
                labelText: 'Código del equipo',
                hintText: 'Ej. TR8K2P',
              )),
              onSubmitted: (_) => _verificarCodigo(),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: _verificando ? null : _verificarCodigo,
                child: _verificando
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                      )
                    : const Text('Continuar'),
              ),
            ),
          ],
        ),
      );
    }

    return PantallaAcceso(
      encabezado: encabezado,
      tarjeta: !_soyNuevo
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Elige tu nombre en la lista.'),
                const SizedBox(height: 12),
                for (final miembro in _sinReclamar)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text(miembro.nombre),
                      subtitle: Text(miembro.roles.map((r) => r.nombreVisible).join(' · ')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _confirmando ? null : () => _elegir(miembro),
                    ),
                  ),
                const SizedBox(height: 4),
                OutlinedButton(
                  onPressed: () => setState(() => _soyNuevo = true),
                  child: const Text('No me encuentro en la lista'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('¿Cómo te llamas?'),
                const SizedBox(height: 12),
                TextField(
                  focusNode: _tuNombreController.foco,
                  controller: _tuNombreController,
                  autofocus: true,
                  decoration:
                      _tuNombreController.decorar(const InputDecoration(labelText: 'Tu nombre')),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _confirmando ? null : _confirmarNuevo,
                    child: _confirmando
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                          )
                        : const Text('Sumarme al equipo'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() => _soyNuevo = false),
                  child: const Text('Volver a la lista'),
                ),
              ],
            ),
    );
  }
}
