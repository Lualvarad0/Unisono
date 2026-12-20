import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/firestore/repositorio.dart';
import '../../models/cancion.dart';
import '../../models/miembro.dart';
import '../../models/ritmo.dart';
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
import '../actividades/actividad_utils.dart';
import '../actividades/componentes_setlist.dart';
import 'vista_en_vivo_screen.dart';

enum AccesoServicio { normal, iniciar, seguir }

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
      appBar: AppBar(title: const Text('En vivo')),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.sesion,
      builder: (context, _) {
        final s = widget.sesion, a = s.actividad;
        if (a == null) return const Center(child: Text('Todavía no hay actividades cargadas.'));
        if (s.incompatible) {
          return const Center(
              child: Padding(padding: EdgeInsets.all(24), child: Text(avisoVersion)));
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
        final t = Theme.of(context), c = t.colorScheme;
        final asignadas = lista.where((e) => e.cantanteId == s.yo.id).length;
        final rol = s.puedeAcordes
            ? 'Músico${s.yo.instrumento == null ? '' : ' (${s.yo.instrumento})'}'
            : 'Cantante';
        final verde =
            t.brightness == Brightness.dark ? const Color(0xff83e9b0) : const Color(0xff136237);
        return ListView(padding: const EdgeInsets.all(16), children: [
          if (s.activa)
            Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: verde.withValues(alpha: .12), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s.lider} inició ${a.nombre}',
                      style: TextStyle(color: verde, fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(
                      s.conectados > 0
                          ? 'Wi-Fi del lugar · ${s.conectados} conectados'
                          : s.enLinea
                              ? 'Por internet'
                              : 'Esperando conexión',
                      style: TextStyle(color: verde))
                ]))
          else ...[
            Text(a.nombre, style: t.textTheme.headlineSmall),
            Text(formatearFechaActividad(a.fecha)),
            // onModoEnVivoIniciado usa el primer cambio de cancionActivaId (docs/API.md).
            if (!s.esLider)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('Todavía no empieza. Te avisamos cuando ${s.lider} inicie.'))
          ],
          if (s.activa || s.dirige)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                        onPressed: listo ? _entrar : null,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(s.activa ? 'Entrar al servicio' : 'Iniciar y dirigir')))),
          if (!listo)
            Text(!s.completo
                ? 'Faltan alabanzas por sincronizar.'
                : s.pasos.isEmpty
                    ? 'No hay secciones para mostrar.'
                    : 'Esperando el programa actualizado.'),
          if (s.activa)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text.rich(TextSpan(text: 'Entras como ', children: [
                      TextSpan(text: rol, style: const TextStyle(fontWeight: FontWeight.bold)),
                      TextSpan(
                          text: s.dirige
                              ? '. Dirigirás al equipo.'
                              : '. Verás ${s.puedeAcordes ? 'letra y acordes' : 'solo la letra'} y seguirás a ${s.lider}. Cantas $asignadas ${asignadas == 1 ? 'alabanza' : 'alabanzas'}.')
                    ])))),
          if (s.activa && s.dirige)
            TextButton(
                onPressed: () async {
                  if (await confirmar(context,
                          titulo: '¿Detener para todos?',
                          mensaje: 'El equipo dejará de seguirte.',
                          textoConfirmar: 'Detener') &&
                      context.mounted) {
                    s.detener();
                  }
                },
                child: const Text('Detener para todos')),
          if (s.sinConexion) const Text('Sin conexión con el equipo'),
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                  'Wi-Fi del lugar ${s.localDisponible ? '✓' : '—'} · Internet ${s.enLinea ? '✓' : '—'}',
                  style: TextStyle(color: c.onSurfaceVariant))),
          if (!s.localDisponible) ...[
            Text(
                '${s.enLinea ? 'Solo por internet. ' : ''}Activa Bluetooth y ubicación para usar el Wi-Fi del lugar.'),
            OutlinedButton(onPressed: widget.pedirPermisos, child: const Text('Activar permisos'))
          ],
          for (final b in a.bloquesOrdenados)
            if (lista.any((e) => e.bloqueId == b.id)) ...[
              Padding(
                  padding: const EdgeInsets.only(top: 22, bottom: 8),
                  child: Row(children: [
                    PuntoBloque(b, widget.ritmos),
                    const SizedBox(width: 8),
                    Expanded(child: Text(b.nombre, style: t.textTheme.titleMedium))
                  ])),
              for (final (i, e) in lista.indexed)
                if (e.bloqueId == b.id) ...[
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(radius: 16, child: Text('${i + 1}')),
                      title: Text(s.canciones[e.cancionId]?.titulo ?? 'Por sincronizar'),
                      subtitle:
                          Text('Canta: ${e.cantanteId == s.yo.id ? 'tú' : s.nombre(e.cantanteId)}'),
                      trailing: Text(
                          Acorde.parse(s.canciones[e.cancionId]?.tonoOriginal ?? '')
                              .transponer(e.tonoAsignado)
                              .toString(),
                          style: t.textTheme.titleMedium)),
                  for (final (j, p) in s.pasos.indexed)
                    if (p.entradaIndice == i &&
                        p.parteIndice != null &&
                        (j == 0 || !p.mismaParte(s.pasos[j - 1])))
                      Padding(
                          padding: const EdgeInsets.fromLTRB(48, 0, 8, 6),
                          child: Text('${p.parteIndice! + 1} · ${p.titulo} · ${p.tono}')),
                  if (e.enganchadaConSiguiente && i + 1 < lista.length)
                    const Center(child: Text('🔗 sin pausa')),
                  const Divider(height: 1)
                ]
            ]
        ]);
      });
}
