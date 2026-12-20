import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/firestore/repositorio.dart';
import '../../core/formato_fecha.dart';
import '../../core/theme/app_theme.dart';
import '../../models/actividad.dart';
import '../../models/bloque_setlist.dart';
import '../../models/cancion.dart';
import '../../models/miembro.dart';
import '../../models/ritmo.dart';
import '../../models/setlist_entry.dart';
import '../../repositories/actividad_repository.dart';
import '../../repositories/miembro_repository.dart';
import '../../repositories/nota_repository.dart';
import '../../services/autenticacion_service.dart';
import '../../services/chordpro/acorde.dart';
import '../../services/conectividad_service.dart';
import '../../services/en_vivo/sesion_en_vivo.dart';
import '../../services/preferencias_service.dart';
import '../../services/sync_local/conexion_local_service.dart';
import '../../services/sync_local/permisos_sync_local.dart';
import '../../widgets/dialogo_unisono.dart';
import '../../widgets/estilo/ecualizador_animado.dart';
import '../../widgets/estilo/franja_ondas.dart';
import '../../widgets/estilo/punto_en_vivo.dart';
import '../../widgets/estilo/tarjeta_flotante.dart';
import '../actividades/actividad_utils.dart';
import '../actividades/componentes_setlist.dart';
import 'vista_en_vivo_screen.dart';

enum AccesoServicio { normal, iniciar, seguir }

const _ambarFondoClaro = Color(0xFFFFF4E0), _ambarFondoOscuro = Color(0xFF33270F);
const _ambarTextoClaro = Color(0xFF5A3A00), _ambarTextoOscuro = Color(0xFFF2B65A);

/// La entrada mantiene las suscripciones mientras la ruta del lector está encima.
class EnVivoScreen extends StatefulWidget {
  const EnVivoScreen({super.key, this.actividadId, this.acceso = AccesoServicio.normal});
  final String? actividadId;
  final AccesoServicio acceso;
  @override
  State<EnVivoScreen> createState() => _EnVivoScreenState();
}

class _EnVivoScreenState extends State<EnVivoScreen> {
  final _subs = <StreamSubscription<dynamic>>[];
  late final _local = context.read<ConexionLocalService>();
  SesionEnVivo? _sesion;
  List<Ritmo> _ritmos = [];
  bool _cargando = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _conectar();
  }

  void _fallo(Object error) {
    if (mounted) {
      setState(() => _error = 'No se pudo cargar el servicio. Vuelve a entrar en En vivo.');
    }
  }

  Future<void> _conectar() async {
    try {
      final uid = context.read<AutenticacionService>().usuarioActual?.uid;
      final yo = uid == null ? null : await context.read<MiembroRepository>().buscarPorUid(uid);
      if (!mounted) return;
      if (yo == null) {
        setState(() => _error = 'No se encontró tu perfil en este equipo.');
        return;
      }
      final repo = context.read<ActividadRepository>();
      final s = _sesion =
          SesionEnVivo(yo: yo, publicarNube: repo.transmitir, publicarLocal: _local.transmitir);
      _local.conectados.addListener(_red);
      _local.disponibles.addListener(_red);
      _red();
      _subs.addAll([
        _local.estados.listen(s.recibir),
        context
            .read<ConectividadService>()
            .watchEnLinea()
            .listen((v) => s.red(internet: v), onError: (Object _) => s.red(internet: false)),
        context.read<Repositorio<Miembro>>().watchAll().listen(s.actualizarEquipo, onError: _fallo),
        context.read<Repositorio<Ritmo>>().watchAll().listen((v) {
          if (mounted) {
            setState(() => _ritmos = [...v]..sort((a, b) => a.nombre.compareTo(b.nombre)));
            s.actualizarRitmos(_ritmos);
          }
        }, onError: (Object _) {}),
        context
            .read<Repositorio<Cancion>>()
            .watchAll()
            .listen(s.actualizarCanciones, onError: _fallo),
        context
            .read<NotaRepository>()
            .watchVisiblesPara(uid!)
            .listen(s.actualizarNotas, onError: (Object _) => s.actualizarNotas([])),
        repo.watchOrdenadasPorFecha().listen((lista) {
          for (final a in lista) {
            final e = _local.ultimoEstado(a.id);
            if (e != null) s.recibir(e);
          }
          // Desde Setlists la fecha elegida puede no ser la más próxima.
          final id = widget.actividadId;
          s.actualizarActividades(id == null ? lista : lista.where((a) => a.id == id).toList());
          if (mounted) setState(() => _cargando = false);
        }, onError: _fallo)
      ]);
    } catch (e) {
      _fallo(e);
    }
  }

  void _red() => _sesion?.red(pares: _local.conectados.value, disponible: _local.disponibles.value);
  Future<void> _permisos() async {
    final s = _sesion!;
    if (await pedirPermisosSyncLocal().catchError((Object _) => false) && mounted) {
      await _local.iniciar(nombreDispositivo: s.yo.nombre, esLider: s.esLider);
    }
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    if (_sesion != null) {
      _local.conectados.removeListener(_red);
      _local.disponibles.removeListener(_red);
      _sesion!.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: _error != null
          ? Center(child: Text(_error!))
          : _cargando
              ? const Center(child: CircularProgressIndicator())
              : EntradaServicio(
                  acceso: widget.acceso,
                  sesion: _sesion!,
                  ritmos: _ritmos,
                  pedirPermisos: _permisos));
}

class EntradaServicio extends StatefulWidget {
  const EntradaServicio(
      {super.key,
      required this.sesion,
      required this.ritmos,
      required this.pedirPermisos,
      this.acceso = AccesoServicio.normal});
  final AccesoServicio acceso;
  final SesionEnVivo sesion;
  final List<Ritmo> ritmos;
  final VoidCallback pedirPermisos;
  @override
  State<EntradaServicio> createState() => _EntradaServicioState();
}

class _EntradaServicioState extends State<EntradaServicio> {
  bool _dentro = false;
  bool _accesoProcesado = false;
  String? _ultima;
  Future<void> _entrar() async {
    final s = widget.sesion;
    if (_dentro || !s.completo || s.pasos.isEmpty || s.incompatible) return;
    if (!s.activa) s.iniciar();
    if (!s.activa || s.actual == null) return;
    _dentro = true;
    _ultima = s.sesionId;
    s.fijar(true);
    final prefs = context.read<PreferenciasService>();
    if (s.sesionId.isNotEmpty) unawaited(prefs.recordarSesion(s.usuario, s.sesionId));
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VistaEnVivoScreen(sesion: s)));
    if (!mounted) return;
    _dentro = false;
    s.fijar(false);
  }

  Future<void> _detener() async {
    if (await confirmar(context,
        titulo: '¿Terminar el servicio para todos?',
        mensaje: 'El equipo dejará de seguirte.',
        textoConfirmar: 'Terminar')) {
      widget.sesion.detener();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.sesion,
      builder: (context, _) {
        final s = widget.sesion, a = s.actividad;
        if (a == null) {
          return const SafeArea(child: Center(child: Text('Todavía no hay actividades cargadas.')));
        }
        if (s.incompatible) {
          return const SafeArea(
              child:
                  Center(child: Padding(padding: EdgeInsets.all(24), child: Text(avisoVersion))));
        }
        final lista = s.entradas;
        final listo = s.completo && s.pasos.isNotEmpty && (!s.activa || s.actual != null);
        // Consume el acceso directo una vez. Volver del lector no debe
        // reiniciar una transmisión que acaba de terminar.
        if (!_accesoProcesado &&
            widget.acceso != AccesoServicio.normal &&
            listo &&
            (s.activa || (widget.acceso == AccesoServicio.iniciar && s.dirige))) {
          _accesoProcesado = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
            if (s.activa || (widget.acceso == AccesoServicio.iniciar && s.dirige)) {
              _entrar();
            } else {
              setState(() {});
            }
          });
          return const Center(child: CircularProgressIndicator());
        }
        if (!_dentro &&
            listo &&
            s.activa &&
            _ultima != s.sesionId &&
            context.read<PreferenciasService>().yaEntro(s.usuario, s.sesionId)) {
          final id = s.sesionId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && s.activa && s.sesionId == id) _entrar();
          });
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(padding: EdgeInsets.zero, children: [
          Stack(clipBehavior: Clip.none, children: [
            Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: FranjaOndas(
                    child: _EncabezadoFranja(
                        s: s,
                        actividad: a,
                        cantidad: lista.length,
                        mostrarMenu: s.dirige && s.activa,
                        onDetener: _detener))),
            Padding(
                padding: const EdgeInsets.only(top: 210, left: 16, right: 16),
                child: TarjetaFlotante(
                    child: _TarjetaEstado(
                        s: s,
                        listo: listo,
                        pedirPermisos: widget.pedirPermisos,
                        onEntrar: _entrar)))
          ]),
          if (lista.isNotEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                child: _OrdenServicio(s: s, ritmos: widget.ritmos, actividad: a, lista: lista))
        ]);
      });
}

class _EncabezadoFranja extends StatelessWidget {
  const _EncabezadoFranja(
      {required this.s,
      required this.actividad,
      required this.cantidad,
      required this.mostrarMenu,
      required this.onDetener});
  final SesionEnVivo s;
  final Actividad actividad;
  final int cantidad;
  final bool mostrarMenu;
  final VoidCallback onDetener;
  @override
  Widget build(BuildContext context) {
    final Color colorEstado;
    final String textoEstado;
    final bool punto;
    if (s.sinConexion) {
      colorEstado = const Color(0xFFF2B65A);
      textoEstado = 'Sin conexión';
      punto = false;
    } else if (s.activa) {
      colorEstado = Colors.white;
      textoEstado = 'En vivo';
      punto = true;
    } else {
      colorEstado = FranjaOndas.textoSecundario;
      textoEstado = 'Esperando';
      punto = false;
    }
    final dia = diasSemana[actividad.fecha.weekday - 1];
    final diaCorto = '${dia[0].toUpperCase()}${dia.substring(1)} ${actividad.fecha.day}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 4),
      Row(children: [
        const Expanded(
            child: Text('En vivo',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800))),
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (punto) ...[const PuntoEnVivo(), const SizedBox(width: 6)],
              Text(textoEstado,
                  style: TextStyle(color: colorEstado, fontSize: 12, fontWeight: FontWeight.w800))
            ])),
        if (mostrarMenu)
          PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              onSelected: (_) => onDetener(),
              itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'detener',
                        child: Text('Detener para todos',
                            style: TextStyle(color: ColoresAviso.of(context).peligroTexto)))
                  ])
      ]),
      const SizedBox(height: 16),
      Text(actividad.nombre,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800, height: 1.15)),
      const SizedBox(height: 6),
      Text('$diaCorto · ${formatearHora(actividad.fecha)} · ${cantidadAlabanzas(cantidad)}',
          style: const TextStyle(color: FranjaOndas.textoSecundario, fontSize: 12))
    ]);
  }
}

class _TarjetaEstado extends StatelessWidget {
  const _TarjetaEstado(
      {required this.s, required this.listo, required this.pedirPermisos, required this.onEntrar});
  final SesionEnVivo s;
  final bool listo;
  final VoidCallback pedirPermisos;
  final VoidCallback onEntrar;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), c = t.colorScheme;
    final oscuro = t.brightness == Brightness.dark;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!s.activa && s.dirige) ...[
        SizedBox(
            height: 56,
            child: FilledButton.icon(
                onPressed: listo ? onEntrar : null,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Iniciar y dirigir',
                    style: TextStyle(fontWeight: FontWeight.w700)))),
        const SizedBox(height: 10),
        Text('Todos los que estén cerca entran contigo',
            textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant))
      ] else if (s.activa) ...[
        Row(children: [
          EcualizadorAnimado(color: c.primary),
          const SizedBox(width: 12),
          Expanded(
              child: Text('${s.lider} inició ${s.actividad!.nombre}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)))
        ]),
        const SizedBox(height: 14),
        SizedBox(
            height: 56,
            child: FilledButton(
                onPressed: listo ? onEntrar : null,
                child: const Text('Entrar', style: TextStyle(fontWeight: FontWeight.w700))))
      ] else ...[
        Row(children: [
          EcualizadorAnimado(animar: false, color: c.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
              child: Text('Todavía no empieza. Te avisamos cuando ${s.lider} inicie.',
                  style: TextStyle(color: c.onSurfaceVariant)))
        ])
      ],
      if (!listo) ...[
        const SizedBox(height: 10),
        Text(
            !s.completo
                ? 'Faltan alabanzas por sincronizar.'
                : s.pasos.isEmpty
                    ? 'No hay secciones para mostrar.'
                    : 'Esperando el programa actualizado.',
            style: TextStyle(color: c.onSurfaceVariant))
      ],
      if (!s.localDisponible) ...[
        const SizedBox(height: 14),
        Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: oscuro ? _ambarFondoOscuro : _ambarFondoClaro,
                borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.warning_amber_rounded,
                    color: oscuro ? _ambarTextoOscuro : _ambarTextoClaro, size: 18),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        '${s.enLinea ? 'Solo por internet. ' : ''}Activa Bluetooth y ubicación para usar el Wi-Fi del lugar.',
                        style: TextStyle(
                            color: oscuro ? _ambarTextoOscuro : _ambarTextoClaro, fontSize: 13)))
              ]),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: pedirPermisos, child: const Text('Activar permisos'))
            ]))
      ]
    ]);
  }
}

class _OrdenServicio extends StatelessWidget {
  const _OrdenServicio(
      {required this.s, required this.ritmos, required this.actividad, required this.lista});
  final SesionEnVivo s;
  final List<Ritmo> ritmos;
  final Actividad actividad;
  final List<SetlistEntry> lista;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Orden del servicio', style: t.textTheme.titleLarge),
      const SizedBox(height: 10),
      for (final b in actividad.bloquesOrdenados)
        if (lista.any((e) => e.bloqueId == b.id))
          _Bloque(s: s, ritmos: ritmos, bloque: b, lista: lista)
    ]);
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque({required this.s, required this.ritmos, required this.bloque, required this.lista});
  final SesionEnVivo s;
  final List<Ritmo> ritmos;
  final BloqueSetlist bloque;
  final List<SetlistEntry> lista;
  @override
  Widget build(BuildContext context) {
    final color = colorDeBloque(context, bloque, ritmos);
    final filas = lista.where((e) => e.bloqueId == bloque.id).length;
    return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(bloque.nombre,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                Text(cantidadAlabanzas(filas),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
              ])),
          for (final (i, e) in lista.indexed)
            if (e.bloqueId == bloque.id) ...[
              _FilaAlabanza(s: s, e: e, numero: i + 1, color: color),
              for (final (j, p) in s.pasos.indexed)
                if (p.entradaIndice == i &&
                    p.parteIndice != null &&
                    (j == 0 || !p.mismaParte(s.pasos[j - 1])))
                  Padding(
                      padding: const EdgeInsets.fromLTRB(44, 0, 8, 8),
                      child: Text('${p.parteIndice! + 1} · ${p.titulo} · ${p.tono}',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
              if (e.enganchadaConSiguiente && i + 1 < lista.length)
                _ConectorEnganchada(color: color)
            ]
        ]));
  }
}

class _FilaAlabanza extends StatelessWidget {
  const _FilaAlabanza(
      {required this.s, required this.e, required this.numero, required this.color});
  final SesionEnVivo s;
  final SetlistEntry e;
  final int numero;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final esTuTurno = e.cantanteId == s.yo.id;
    final titulo = s.canciones[e.cancionId]?.titulo ?? 'Por sincronizar';
    final tono = Acorde.parse(s.canciones[e.cancionId]?.tonoOriginal ?? '')
        .transponer(e.tonoAsignado)
        .toString();
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          CircleAvatar(radius: 14, child: Text('$numero')),
          const SizedBox(width: 10),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(esTuTurno ? 'Canta: tú' : 'Canta: ${s.nombre(e.cantanteId)}',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: esTuTurno ? FontWeight.w700 : FontWeight.w400,
                    color: esTuTurno ? c.primary : c.onSurfaceVariant))
          ])),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color.withValues(alpha: .4))),
              child: Text(tono, style: TextStyle(color: color, fontWeight: FontWeight.w800)))
        ]));
  }
}

class _ConectorEnganchada extends StatelessWidget {
  const _ConectorEnganchada({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(left: 44, bottom: 4),
      child: Row(children: [
        const Icon(Icons.link, size: 15, color: Color(0xFFBA5D07)),
        const SizedBox(width: 6),
        const Text('sin pausa',
            style: TextStyle(color: Color(0xFFBA5D07), fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: color.withValues(alpha: .25)))
      ]));
}
