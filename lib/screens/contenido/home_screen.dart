import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';
import 'package:app_alabanzas/screens/actividades/agregar_actividad_screen.dart';
import 'package:app_alabanzas/screens/actividades/detalle_actividad_screen.dart';
import 'package:app_alabanzas/screens/contenido/agregar_alabanza_screen.dart';
import 'package:app_alabanzas/screens/contenido/cancion_utils.dart';
import 'package:app_alabanzas/screens/contenido/detalle_alabanza_screen.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/screens/ejercicios/ejercicios_screen.dart';
import 'package:app_alabanzas/screens/equipo/equipo_screen.dart';
import 'package:app_alabanzas/screens/notas/mis_notas_screen.dart';
import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:app_alabanzas/widgets/calendario_mensual.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/core/genero_colores.dart';
import 'package:app_alabanzas/widgets/tira_semana.dart';
import 'package:app_alabanzas/widgets/estilo/franja_ondas.dart';
import 'package:app_alabanzas/widgets/estilo/punto_en_vivo.dart';
import 'package:app_alabanzas/widgets/estilo/tarjeta_flotante.dart';
import 'package:app_alabanzas/widgets/estilo/ecualizador_animado.dart';
import 'package:app_alabanzas/core/formato_fecha.dart';

/// Resumen del equipo, la próxima actividad y el repertorio reciente.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onModoEnVivo, required this.onRepertorio});

  /// Cambia a la pestaña "En vivo" del shell — ver `PrincipalShellScreen`.
  final VoidCallback onModoEnVivo, onRepertorio;

  static String _saludo() {
    final hora = DateTime.now().hour;
    // Madrugada (0-5) cae en "noches", no en "días" — a nadie le dicen
    // "buenos días" a las 2 de la mañana.
    if (hora < 6) return 'Buenas noches';
    if (hora < 12) return 'Buenos días ☀️';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    return MultiProvider(
        providers: [
          FutureProvider<Miembro?>(
              initialData: null,
              create: (ctx) => uid == null
                  ? Future.value(null)
                  : ctx.read<MiembroRepository>().buscarPorUid(uid),
              catchError: (_, __) => null),
          _datos<Actividad>(),
          _datos<Cancion>(),
          _datos<Miembro>(),
          _datos<Ritmo>(),
          _datos<Artista>(),
        ],
        child: ListView(padding: EdgeInsets.zero, children: [
          Stack(clipBehavior: Clip.none, children: [
            Positioned(top: 0, left: 0, right: 0, child: FranjaOndas(child: _Franja(_saludo()))),
            Padding(
                padding: const EdgeInsets.only(top: 210, left: 16, right: 16),
                child: TarjetaFlotante(child: _TarjetaProximoServicio(onModoEnVivo)))
          ]),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
                const _CalendarioDashboard(),
                const _Accesos(),
                _Recientes(onRepertorio)
              ]))
        ]));
  }

  /// Una suscripción por colección, compartida entre las secciones.
  StreamProvider<List<T>?> _datos<T>() => StreamProvider<List<T>?>(
      initialData: null,
      create: (ctx) => ctx.read<Repositorio<T>>().watchAll(),
      catchError: (_, __) => null);
}

const _seccion = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
const _fila = TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.25);
TextStyle _secundario(BuildContext context) =>
    TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.3);

void _abrir(BuildContext context, Widget pantalla) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => pantalla));

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.child, {this.radio = 14});
  final Widget child;
  final double radio;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
        color: c.brightness == Brightness.dark ? c.surfaceContainer : c.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radio), side: BorderSide(color: c.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: child);
  }
}

/// Próxima actividad futura, la misma que usa la tarjeta de "Próximo
/// servicio" — se calcula acá también porque la franja necesita el
/// nombre de la actividad para el título dinámico.
Actividad? _proximaActividad(List<Actividad>? actividades, DateTime ahora) {
  if (actividades == null) return null;
  final proximas = actividades.where((a) => a.fecha.isAfter(ahora)).toList()
    ..sort((a, b) => a.fecha.compareTo(b.fecha));
  return proximas.firstOrNull;
}

String _diaCapitalizado(DateTime fecha) {
  final dia = diasSemana[fecha.weekday - 1];
  return '${dia[0].toUpperCase()}${dia.substring(1)}';
}

/// "Hoy tocas en {actividad}" / "Mañana es {actividad}" / "{Domingo}
/// tocas en {actividad}" / "No hay servicios programados" — según haya o
/// no una próxima actividad, cuándo es, y si el usuario canta en ella.
String _tituloFranja(Actividad? proxima, DateTime ahora, bool tocaUsuario) {
  if (proxima == null) return 'No hay servicios programados';
  final relativa = etiquetaRelativa(proxima.fecha, ahora);
  final cuando =
      relativa == 'Hoy' || relativa == 'Mañana' ? relativa : _diaCapitalizado(proxima.fecha);
  return '$cuando ${tocaUsuario ? 'tocas en' : 'es'} ${proxima.nombre}';
}

class _Franja extends StatefulWidget {
  const _Franja(this.saludo);
  final String saludo;
  @override
  State<_Franja> createState() => _FranjaState();
}

class _FranjaState extends State<_Franja> {
  late final _enLinea = context.read<ConectividadService>().watchEnLinea();

  @override
  Widget build(BuildContext context) {
    final miembro = context.watch<Miembro?>();
    final nombre = miembro?.nombre.trim() ?? '';
    final foto = miembro?.fotoUrl;
    final equipo = context.watch<Equipo>().nombre;
    final ahora = DateTime.now();
    final proxima = _proximaActividad(context.watch<List<Actividad>?>(), ahora);
    final tocaUsuario = proxima != null &&
        miembro != null &&
        proxima.setlist.any((e) => e.cantanteId == miembro.id);
    final listo = context.watch<List<Cancion>?>() != null;
    return StreamBuilder<bool>(
        stream: _enLinea,
        builder: (context, snap) {
          final enLinea = snap.data;
          final alDia = listo && enLinea == true;
          final sincronizando = !snap.hasError && (!listo || enLinea == null);
          final texto = snap.hasError
              ? 'Estado no disponible'
              : sincronizando
                  ? 'Sincronizando…'
                  : alDia
                      ? 'Al día'
                      : 'Sin conexión';
          final pastilla = InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => SafeArea(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ListTile(
                            leading: const Icon(Icons.library_music_outlined),
                            title: Text(
                                listo ? 'Repertorio sincronizado' : 'Sincronizando repertorio…')),
                        ListTile(
                            leading: Icon(enLinea == true
                                ? Icons.cloud_done_outlined
                                : Icons.cloud_off_outlined),
                            title: Text(snap.hasError
                                ? 'No se pudo comprobar la conexión'
                                : enLinea == null
                                    ? 'Comprobando conexión…'
                                    : enLinea
                                        ? 'En línea'
                                        : 'Sin conexión'))
                      ]))),
              child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.white.withValues(alpha: .3))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (sincronizando)
                      const SizedBox.square(
                          dimension: 12,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    else if (snap.hasError)
                      const Icon(Icons.help_outline, size: 14, color: Colors.white)
                    else if (alDia)
                      const PuntoEnVivo(tamano: 7)
                    else
                      Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                              shape: BoxShape.circle, color: Color(0xFFF2B65A))),
                    const SizedBox(width: 6),
                    Flexible(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(texto,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white))))
                  ])));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              _Avatar(
                  foto: foto,
                  inicial: nombre.isEmpty ? '?' : nombre.characters.first.toUpperCase()),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.saludo,
                    style: const TextStyle(fontSize: 13, color: FranjaOndas.textoSecundario)),
                Text(nombre,
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis)
              ])),
              const SizedBox(width: 8),
              pastilla
            ]),
            const SizedBox(height: 18),
            Text(equipo, style: const TextStyle(fontSize: 13, color: FranjaOndas.textoSecundario)),
            const SizedBox(height: 4),
            Text(_tituloFranja(proxima, ahora, tocaUsuario),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 25, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15))
          ]);
        });
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.foto, required this.inicial});
  final String? foto;
  final String inicial;
  @override
  Widget build(BuildContext context) {
    final foto = this.foto;
    if (foto != null && foto.isNotEmpty) {
      return ClipOval(
          child: Image.network(foto,
              width: 46,
              height: 46,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _iniciales()));
    }
    return _iniciales();
  }

  Widget _iniciales() => Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Color(0xFFDCE6FF)])),
      child: Text(inicial,
          style: const TextStyle(
              color: Color(0xFF1F55D0), fontWeight: FontWeight.w800, fontSize: 18)));
}

class _CalendarioDashboard extends StatelessWidget {
  const _CalendarioDashboard();

  bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _alTocarDia(
    BuildContext context,
    DateTime dia,
    List<Actividad> actividades,
    bool esLider,
  ) {
    final delDia = actividades.where((a) => _mismoDia(a.fecha, dia)).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    if (delDia.isEmpty) {
      if (!esLider) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AgregarActividadScreen(fechaInicial: dia),
        ),
      );
      return;
    }
    if (delDia.length == 1) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DetalleActividadScreen(actividadId: delDia.first.id),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final actividad in delDia)
              ListTile(
                leading: const Icon(Icons.event_outlined),
                title: Text(actividad.nombre),
                subtitle: Text(
                  '${formatearHora(actividad.fecha)} · '
                  '${cantidadAlabanzas(actividad.setlist.length)}',
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DetalleActividadScreen(actividadId: actividad.id),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  static const _puntoServicio = Color(0xFFE3922B);

  /// Próximo servicio de esta semana civil (lunes a domingo) que no sea
  /// el que ya muestra la tarjeta principal — para la línea secundaria
  /// debajo de la tira. `null` si no hay otro.
  Actividad? _siguienteDeLaSemana(List<Actividad> actividades, DateTime ahora) {
    final lunes = DateTime(ahora.year, ahora.month, ahora.day + 1 - ahora.weekday);
    final domingo = DateTime(ahora.year, ahora.month, ahora.day + 8 - ahora.weekday);
    final proximas = actividades.where((a) => a.fecha.isAfter(ahora)).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    for (final a in proximas.skip(1)) {
      if (!a.fecha.isBefore(lunes) && a.fecha.isBefore(domingo)) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final actividades = context.watch<List<Actividad>?>() ?? const <Actividad>[];
    final lider = context.watch<Miembro?>()?.roles.contains(RolMiembro.lider) ?? false;
    final dias = {for (final a in actividades) DateUtils.dateOnly(a.fecha)};
    final siguiente = _siguienteDeLaSemana(actividades, DateTime.now());
    void tocar(DateTime dia) => _alTocarDia(context, dia, actividades, lider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
            child:
                Text('Esta semana', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.primary),
            onPressed: () async {
              final dia = await showModalBottomSheet<DateTime>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (sheet) => SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: CalendarioMensual(
                          diasConActividad: dias,
                          onDiaSeleccionado: (dia) => Navigator.pop(sheet, dia))));
              if (dia != null && context.mounted) tocar(dia);
            },
            child: const Text('Ver mes'))
      ]),
      const SizedBox(height: 8),
      Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
          child: TiraSemana(
              diasConActividad: dias,
              onDiaSeleccionado: tocar,
              colorPuntoServicio: _puntoServicio)),
      if (siguiente != null) ...[
        const SizedBox(height: 8),
        Row(children: [
          Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _puntoServicio)),
          const SizedBox(width: 6),
          Expanded(
              child: Text(
                  'Días con servicio · ${_diaCapitalizado(siguiente.fecha)}: ${siguiente.nombre}',
                  style: _secundario(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis))
        ])
      ]
    ]);
  }
}

class _TarjetaProximoServicio extends StatelessWidget {
  const _TarjetaProximoServicio(this.onModoEnVivo);
  final VoidCallback onModoEnVivo;
  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final actividades = context.watch<List<Actividad>?>();
    if (actividades == null) return const LinearProgressIndicator();
    final proxima = _proximaActividad(actividades, ahora);
    final lider = context.watch<Miembro?>()?.roles.contains(RolMiembro.lider) ?? false;
    final c = Theme.of(context).colorScheme;
    const forma = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
            child: Text('PRÓXIMO SERVICIO',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                    color: c.primary))),
        if (proxima != null) _PastillaEstado(proxima: proxima, ahora: ahora)
      ]),
      const SizedBox(height: 10),
      if (proxima == null) ...[
        Row(children: [
          EcualizadorAnimado(animar: false, color: c.onSurfaceVariant),
          const SizedBox(width: 12),
          const Expanded(child: Text('No hay servicios programados', style: _seccion))
        ]),
        if (lider) ...[
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () => _abrir(context, const AgregarActividadScreen()),
              child: const Text('Programar servicio'))
        ]
      ] else ...[
        Text(proxima.nombre,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        Text(
            '${formatearFechaActividad(proxima.fecha)} · ${formatearHora(proxima.fecha)} · ${cantidadAlabanzas(proxima.setlist.length)}',
            style: _secundario(context)),
        const SizedBox(height: 14),
        _VistaSetlist(proxima),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
              flex: 5,
              child: SizedBox(
                  height: 50,
                  child: OutlinedButton(
                      style: OutlinedButton.styleFrom(shape: forma),
                      onPressed: () =>
                          _abrir(context, DetalleActividadScreen(actividadId: proxima.id)),
                      child: const Text('Ver setlist', textAlign: TextAlign.center)))),
          const SizedBox(width: 10),
          Expanded(
              flex: 6,
              child: Container(
                  height: 50,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: [
                    BoxShadow(
                        color: const Color(0xFF2F6FED).withValues(alpha: .32),
                        blurRadius: 16,
                        offset: const Offset(0, 6))
                  ]),
                  child: FilledButton(
                      style: FilledButton.styleFrom(shape: forma),
                      onPressed: onModoEnVivo,
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.play_arrow_rounded, size: 18),
                        SizedBox(width: 6),
                        Flexible(child: Text('Iniciar en vivo', textAlign: TextAlign.center))
                      ]))))
        ])
      ]
    ]);
  }
}

/// Cuenta regresiva ámbar ("en 18 h", "en 3 días", "ahora") o, si ya hay
/// una sesión En vivo activa para la actividad, "En vivo ahora".
class _PastillaEstado extends StatelessWidget {
  const _PastillaEstado({required this.proxima, required this.ahora});
  final Actividad proxima;
  final DateTime ahora;
  @override
  Widget build(BuildContext context) {
    final azul = ColoresAviso.of(context);
    final activa = proxima.enVivo;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: activa ? azul.exitoSuave : azul.ambarSuave,
            borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (activa)
            const PuntoEnVivo(tamano: 7)
          else
            Icon(Icons.schedule, size: 14, color: azul.ambarTexto),
          const SizedBox(width: 6),
          Text(activa ? 'En vivo ahora' : cuentaRegresiva(proxima.fecha, ahora),
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: activa ? azul.exito : azul.ambarTexto))
        ]));
  }
}

class _VistaSetlist extends StatelessWidget {
  const _VistaSetlist(this.actividad);
  final Actividad actividad;
  @override
  Widget build(BuildContext context) {
    final canciones = {
      for (final c in context.watch<List<Cancion>?>() ?? const <Cancion>[]) c.id: c
    };
    final miembros = {
      for (final m in context.watch<List<Miembro>?>() ?? const <Miembro>[]) m.id: m.nombre
    };
    final ritmos = {
      for (final r in context.watch<List<Ritmo>?>() ?? const <Ritmo>[]) r.id: r.nombre
    };
    final yo = context.watch<Miembro?>()?.id;
    final entradas = ordenPlano(actividad);
    final c = Theme.of(context).colorScheme;
    final secundario = _secundario(context).copyWith(fontSize: 12);
    final numero = TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.onSurfaceVariant);
    final bloques = actividad.bloquesOrdenados
        .where((b) => actividad.setlist.any((e) => e.bloqueId == b.id))
        .map((b) => b.nombre)
        .join(', ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (entradas.isEmpty)
        Text('Todavía no hay alabanzas en este setlist', style: _secundario(context)),
      ...entradas.take(3).indexed.map((par) {
        final (indice, e) = par;
        final cancion = canciones[e.cancionId];
        final esTuTurno = e.cantanteId == yo;
        final nombreCantante = esTuTurno ? 'Tú' : miembros[e.cantanteId];
        final genero = cancion == null ? null : ritmos[cancion.ritmoId];
        final detalle = [
          if (genero != null && genero.isNotEmpty) genero,
          if (nombreCantante != null && nombreCantante.isNotEmpty) 'canta $nombreCantante'
        ].join(' · ');
        return Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: indice == 0
                ? null
                : BoxDecoration(
                    border: Border(top: BorderSide(color: c.outlineVariant, width: .5))),
            child: Row(children: [
              SizedBox(width: 20, child: Text('${indice + 1}', style: numero)),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cancion?.titulo ?? 'Alabanza no disponible',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                if (detalle.isNotEmpty)
                  Text(detalle, style: secundario, maxLines: 1, overflow: TextOverflow.ellipsis)
              ])),
              const SizedBox(width: 8),
              if (cancion != null)
                Container(
                    width: 36,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(transponerTono(cancion.tonoOriginal, e.tonoAsignado),
                        style: TextStyle(fontWeight: FontWeight.w800, color: c.primary)))
            ]));
      }),
      if (entradas.length > 3)
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('+${entradas.length - 3} más${bloques.isEmpty ? '' : ' · $bloques'}',
                style: secundario))
    ]);
  }
}

class _Accesos extends StatelessWidget {
  const _Accesos();
  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    Widget acceso(
            {required IconData icono,
            required Color fondoClaro,
            required Color iconoClaro,
            required Color iconoOscuro,
            required String nombre,
            required String segundaLinea,
            required Widget pantalla}) =>
        Expanded(
            child: _Tarjeta(
                radio: 14,
                InkWell(
                    onTap: () => _abrir(context, pantalla),
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                  color: oscuro ? Colors.white.withValues(alpha: .07) : fondoClaro,
                                  borderRadius: BorderRadius.circular(14)),
                              child: Icon(icono, color: oscuro ? iconoOscuro : iconoClaro)),
                          const SizedBox(height: 8),
                          Text(nombre,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          Text(segundaLinea,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant))
                        ])))));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Accesos', style: _seccion),
      const SizedBox(height: 10),
      IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        acceso(
            icono: Icons.add,
            fondoClaro: const Color(0xFFEAF0FD),
            iconoClaro: const Color(0xFF1F5BD6),
            iconoOscuro: const Color(0xFF7FA8FF),
            nombre: 'Agregar alabanza',
            segundaLinea: 'alabanza',
            pantalla: const AgregarAlabanzaScreen()),
        acceso(
            icono: Icons.sticky_note_2_outlined,
            fondoClaro: const Color(0xFFFFF1E3),
            iconoClaro: const Color(0xFFA35407),
            iconoOscuro: const Color(0xFFF2B65A),
            nombre: 'Mis notas',
            segundaLinea: 'notas',
            pantalla: const MisNotasScreen()),
        acceso(
            icono: Icons.fitness_center_outlined,
            fondoClaro: const Color(0xFFE6F6EE),
            iconoClaro: const Color(0xFF1E7A4E),
            iconoOscuro: const Color(0xFF6FD3A0),
            nombre: 'Ejercicios',
            segundaLinea: 'practicar',
            pantalla: const EjerciciosScreen()),
        acceso(
            icono: Icons.groups_outlined,
            fondoClaro: const Color(0xFFF1EAFD),
            iconoClaro: const Color(0xFF6B3FC9),
            iconoOscuro: const Color(0xFFB9A0F5),
            nombre: 'Mi equipo',
            segundaLinea: 'integrantes',
            pantalla: const EquipoScreen())
      ]))
    ]);
  }
}

class _Recientes extends StatelessWidget {
  const _Recientes(this.onRepertorio);
  final VoidCallback onRepertorio;
  @override
  Widget build(BuildContext context) {
    final canciones = context.watch<List<Cancion>?>();
    final generosOrdenados = [...context.watch<List<Ritmo>?>() ?? const <Ritmo>[]]
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
    final ritmos = {for (final r in generosOrdenados) r.id: r.nombre};
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: Text('Recientes', style: _seccion)),
        TextButton(
            style: TextButton.styleFrom(foregroundColor: c.primary),
            onPressed: onRepertorio,
            child: const Text('Repertorio'))
      ]),
      if (canciones == null)
        const LinearProgressIndicator()
      else if (canciones.isEmpty)
        Text('Todavía no cargaste ninguna alabanza.', style: _secundario(context))
      else
        _Tarjeta(
            radio: 20,
            Column(
                children: ordenarPorRecientes(canciones).take(3).indexed.map((par) {
              final (indice, cancion) = par;
              final genero = ritmos[cancion.ritmoId];
              final creadaEn = cancion.creadaEn;
              final colorGenero = cancion.ritmoId == null
                  ? c.primary
                  : colorDeGenero(generosOrdenados, cancion.ritmoId!);
              final detalle = [
                if (genero != null && genero.isNotEmpty) genero,
                if (creadaEn != null) formatearTiempoRelativo(creadaEn)
              ].join(' · ');
              return Container(
                  decoration: indice == 0
                      ? null
                      : BoxDecoration(border: Border(top: BorderSide(color: c.outlineVariant))),
                  child: ListTile(
                      minTileHeight: 60,
                      leading: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color.lerp(colorGenero, Colors.white, .2)!,
                                    colorGenero
                                  ]),
                              borderRadius: BorderRadius.circular(12)),
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(cancion.tonoOriginal,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white)))),
                      title: Text(cancion.titulo, style: _fila),
                      subtitle: detalle.isEmpty ? null : Text(detalle, style: _secundario(context)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _abrir(context, DetalleAlabanzaScreen(cancionId: cancion.id))));
            }).toList()))
    ]);
  }
}
