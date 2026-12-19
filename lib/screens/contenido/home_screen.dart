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
import 'package:app_alabanzas/screens/notas/mis_notas_screen.dart';
import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:app_alabanzas/widgets/calendario_mensual.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/widgets/tira_semana.dart';
import 'package:app_alabanzas/widgets/estilo/franja_ondas.dart';
import 'package:app_alabanzas/widgets/estilo/punto_en_vivo.dart';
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
          FranjaOndas(child: _Franja(_saludo())),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: [
                _TarjetaProximoServicio(onModoEnVivo),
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
const _titulo =
    TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3, height: 1.18);
const _fila = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25);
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
    final tocaUsuario =
        proxima != null && miembro != null && proxima.setlist.any((e) => e.cantanteId == miembro.id);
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
                          decoration:
                              const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF2B65A))),
                    const SizedBox(width: 6),
                    Flexible(
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(texto,
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white))))
                  ])));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              _Avatar(foto: foto, inicial: nombre.isEmpty ? '?' : nombre.characters.first.toUpperCase()),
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
              width: 46, height: 46, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _iniciales()));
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
          style: const TextStyle(color: Color(0xFF1F55D0), fontWeight: FontWeight.w800, fontSize: 18)));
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
                  '${TimeOfDay.fromDateTime(actividad.fecha).format(context)} · '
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

  @override
  Widget build(BuildContext context) {
    final actividades = context.watch<List<Actividad>?>() ?? const <Actividad>[];
    final lider = context.watch<Miembro?>()?.roles.contains(RolMiembro.lider) ?? false;
    final dias = {for (final a in actividades) DateUtils.dateOnly(a.fecha)};
    void tocar(DateTime dia) => _alTocarDia(context, dia, actividades, lider);
    return Column(children: [
      Row(children: [
        const Expanded(child: Text('Esta semana', style: _seccion)),
        TextButton(
            style: TextButton.styleFrom(foregroundColor: ColoresAviso.of(context).infoTexto),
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
      TiraSemana(diasConActividad: dias, onDiaSeleccionado: tocar)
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
    final proximas = actividades.where((a) => a.fecha.isAfter(ahora)).toList()
      ..sort((a, b) => a.fecha.compareTo(b.fecha));
    final proxima = proximas.firstOrNull;
    final lider = context.watch<Miembro?>()?.roles.contains(RolMiembro.lider) ?? false;
    final azul = ColoresAviso.of(context);
    final etiqueta = proxima == null ? null : etiquetaRelativa(proxima.fecha, ahora);
    final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    const alto = Size(0, 44);
    const margen = EdgeInsets.symmetric(horizontal: 4);
    return _Tarjeta(
        radio: 16,
        Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                    child: Text('PRÓXIMO SERVICIO',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: azul.infoTexto))),
                if (etiqueta != null && etiqueta.isNotEmpty)
                  Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                          color: azul.infoSuave, borderRadius: BorderRadius.circular(14)),
                      child: Text(etiqueta,
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600, color: azul.infoTexto)))
              ]),
              const SizedBox(height: 6),
              if (proxima == null) ...[
                const Text('No hay servicios programados', style: _seccion),
                if (lider) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                      onPressed: () => _abrir(context, const AgregarActividadScreen()),
                      child: const Text('Programar servicio'))
                ]
              ] else ...[
                Text(formatearFechaActividad(proxima.fecha), style: _titulo),
                const SizedBox(height: 4),
                Text(
                    '${TimeOfDay.fromDateTime(proxima.fecha).format(context)} · ${cantidadAlabanzas(proxima.setlist.length)}',
                    style: _secundario(context)),
                const SizedBox(height: 12),
                _VistaSetlist(proxima),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              shape: forma,
                              minimumSize: alto,
                              padding: margen,
                              foregroundColor: azul.infoTexto),
                          onPressed: () =>
                              _abrir(context, DetalleActividadScreen(actividadId: proxima.id)),
                          child: const Text('Ver setlist', textAlign: TextAlign.center))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: FilledButton(
                          style: FilledButton.styleFrom(
                              shape: forma, minimumSize: alto, padding: margen),
                          onPressed: onModoEnVivo,
                          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.play_arrow_rounded, size: 18),
                            Flexible(child: Text('Iniciar en vivo', textAlign: TextAlign.center))
                          ])))
                ])
              ]
            ])));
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
    final entradas = ordenPlano(actividad);
    final secundario = _secundario(context).copyWith(fontSize: 12);
    return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12)),
        child: Column(spacing: 8, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (entradas.isEmpty)
            Text('Todavía no hay alabanzas en este setlist', style: _secundario(context)),
          ...entradas.take(3).indexed.map((par) {
            final (indice, e) = par;
            final cancion = canciones[e.cancionId];
            final nombre = miembros[e.cantanteId];
            return Row(children: [
              SizedBox(width: 22, child: Text('${indice + 1}', style: secundario)),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(cancion?.titulo ?? 'Alabanza no disponible',
                    style: _fila, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (nombre != null && nombre.isNotEmpty)
                  Text('Canta $nombre',
                      style: secundario, maxLines: 1, overflow: TextOverflow.ellipsis)
              ])),
              const SizedBox(width: 8),
              if (cancion != null)
                Text(transponerTono(cancion.tonoOriginal, e.tonoAsignado),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: ColoresAviso.of(context).infoTexto))
            ]);
          }),
          if (entradas.length > 3) Text('+${entradas.length - 3} más', style: secundario)
        ]));
  }
}

class _Accesos extends StatelessWidget {
  const _Accesos();
  @override
  Widget build(BuildContext context) {
    Widget acceso(IconData icono, String texto, Widget pantalla) => Expanded(
        child: _Tarjeta(
            radio: 12,
            InkWell(
                onTap: () => _abrir(context, pantalla),
                child: Container(
                    constraints: const BoxConstraints(minHeight: 88),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(icono, color: ColoresAviso.of(context).infoTexto),
                          Text(texto,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600, height: 1.2))
                        ])))));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Accesos', style: _seccion),
      const SizedBox(height: 10),
      IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        acceso(Icons.add, 'Agregar alabanza', const AgregarAlabanzaScreen()),
        acceso(Icons.sticky_note_2_outlined, 'Mis notas', const MisNotasScreen()),
        acceso(Icons.fitness_center_outlined, 'Ejercicios', const EjerciciosScreen())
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
    final ritmos = {
      for (final r in context.watch<List<Ritmo>?>() ?? const <Ritmo>[]) r.id: r.nombre
    };
    final artistas = {
      for (final a in context.watch<List<Artista>?>() ?? const <Artista>[]) a.id: a.nombre
    };
    final azul = ColoresAviso.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: Text('Recientes', style: _seccion)),
        TextButton(
            style: TextButton.styleFrom(foregroundColor: ColoresAviso.of(context).infoTexto),
            onPressed: onRepertorio,
            child: const Text('Repertorio'))
      ]),
      if (canciones == null)
        const LinearProgressIndicator()
      else if (canciones.isEmpty)
        Text('Todavía no cargaste ninguna alabanza.', style: _secundario(context))
      else
        _Tarjeta(Column(
            children: ordenarPorRecientes(canciones).take(3).map((c) {
          final detalle = [ritmos[c.ritmoId], artistas[c.artistaId]]
              .whereType<String>()
              .where((t) => t.trim().isNotEmpty)
              .join(' · ');
          return ListTile(
              minTileHeight: 60,
              leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration:
                      BoxDecoration(color: azul.infoSuave, borderRadius: BorderRadius.circular(10)),
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(c.tonoOriginal,
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800, color: azul.infoTexto)))),
              title: Text(c.titulo, style: _fila),
              subtitle: detalle.isEmpty ? null : Text(detalle, style: _secundario(context)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _abrir(context, DetalleAlabanzaScreen(cancionId: c.id)));
        }).toList()))
    ]);
  }
}
