import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/firestore/repositorio.dart';
import '../../core/formato_fecha.dart';
import '../../core/theme/app_theme.dart';
import '../../models/actividad.dart';
import '../../models/cancion.dart';
import '../../models/miembro.dart';
import '../../repositories/miembro_repository.dart';
import '../../services/autenticacion_service.dart';
import '../../widgets/espera_con_aviso.dart';
import '../../widgets/selector_segmentado.dart';
import 'actividad_utils.dart';
import 'agregar_actividad_screen.dart';
import 'detalle_actividad_screen.dart';
import 'acciones_actividad.dart';
import 'componentes_setlist.dart';

enum _FiltroActividades { proximas, anteriores, todas }

class SetlistsScreen extends StatefulWidget {
  const SetlistsScreen({super.key});
  @override
  State<SetlistsScreen> createState() => _SetlistsScreenState();
}

class _SetlistsScreenState extends State<SetlistsScreen> {
  var _filtro = _FiltroActividades.proximas;
  late final _actividades = context.read<Repositorio<Actividad>>().watchAll();
  late final _canciones = context.read<Repositorio<Cancion>>().watchAll();
  late final _uid = context.read<AutenticacionService>().usuarioActual?.uid;
  late final _yo = _uid == null
      ? Future<Miembro?>.value()
      : context.read<MiembroRepository>().buscarPorUid(_uid);

  void _crear([Actividad? original]) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => AgregarActividadScreen(duplicarDesde: original)));
  Future<void> _duplicar(List<Actividad> anteriores) async {
    final original = await showModalBottomSheet<Actividad>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              const ListTile(
                  title: Text('Duplica un setlist',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
              for (final a in anteriores.take(10))
                ListTile(
                    leading: const Icon(Icons.copy_outlined),
                    title: Text(a.nombre),
                    subtitle: Text(
                        '${formatearFechaActividad(a.fecha)} · ${cantidadAlabanzas(a.setlist.length)}'),
                    onTap: () => Navigator.pop(ctx, a))
            ])));
    if (original != null && mounted) _crear(original);
  }

  @override
  Widget build(BuildContext context) => TemaSetlist(child: Builder(builder: _contenido));
  Widget _contenido(BuildContext context) => FutureBuilder<Miembro?>(
      future: _yo,
      builder: (context, yo) {
        final miembro = yo.data;
        final lider = miembro?.roles.contains(RolMiembro.lider) ?? false;
        return Scaffold(
            body: StreamBuilder<List<Actividad>>(
                stream: _actividades,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(child: Text('No se pudieron cargar las actividades'));
                  }
                  if (!snap.hasData) return const EsperaConAviso();
                  final ahora = DateTime.now();
                  final todas = [...snap.data!]..sort((a, b) => b.fecha.compareTo(a.fecha));
                  final previas = todas.where((a) => !a.fecha.isAfter(ahora)).toList();
                  final proximas = todas.reversed.where((a) => a.fecha.isAfter(ahora)).toList();
                  final lista = switch (_filtro) {
                    _FiltroActividades.proximas => proximas,
                    _FiltroActividades.anteriores => previas,
                    _FiltroActividades.todas => todas
                  };
                  final esProxima = _filtro == _FiltroActividades.proximas;
                  return StreamBuilder<List<Cancion>>(
                      stream: _canciones,
                      builder: (context, s) {
                        final canciones = {for (final c in s.data ?? const <Cancion>[]) c.id: c};
                        return ListView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                            children: [
                              Row(children: [
                                const Expanded(
                                    child: Text('Setlists',
                                        style:
                                            TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
                                if (lider)
                                  FilledButton.icon(
                                      onPressed: () => _crear(),
                                      style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 44),
                                          shape: const StadiumBorder()),
                                      icon: const Icon(Icons.add, size: 18),
                                      label: const Text('Actividad'))
                              ]),
                              const SizedBox(height: 16),
                              SelectorSegmentado<_FiltroActividades>(
                                  opciones: _FiltroActividades.values,
                                  valor: _filtro,
                                  onCambiar: (f) => setState(() => _filtro = f),
                                  etiqueta: (f) => switch (f) {
                                        _FiltroActividades.proximas =>
                                          'Próximas · ${proximas.length}',
                                        _FiltroActividades.anteriores => 'Anteriores',
                                        _FiltroActividades.todas => 'Todas'
                                      }),
                              if (lista.isEmpty) ...[
                                const SizedBox(height: 40),
                                Text(
                                    esProxima
                                        ? 'No hay servicios programados'
                                        : todas.isEmpty
                                            ? 'No hay actividades'
                                            : 'No hay actividades anteriores',
                                    textAlign: TextAlign.center),
                                if (lider && (esProxima || todas.isEmpty)) ...[
                                  const SizedBox(height: 16),
                                  FilledButton(
                                      onPressed: () => _crear(),
                                      child: const Text('Programar servicio')),
                                  if (previas.isNotEmpty)
                                    TextButton(
                                        onPressed: () => _duplicar(previas),
                                        child: const Text('Duplicar uno anterior'))
                                ]
                              ],
                              for (final (i, a) in lista.indexed) ...[
                                if (i == 0 || !DateUtils.isSameMonth(a.fecha, lista[i - 1].fecha))
                                  Padding(
                                      padding: const EdgeInsets.only(top: 20, bottom: 10),
                                      child: Text(
                                          '${meses[a.fecha.month - 1][0].toUpperCase()}${meses[a.fecha.month - 1].substring(1)} ${a.fecha.year}',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color:
                                                  Theme.of(context).colorScheme.onSurfaceVariant))),
                                Padding(
                                    key: ValueKey(a.id),
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Dismissible(
                                        key: ValueKey(a.id),
                                        direction:
                                            miembro != null && puedeEliminarActividades(miembro)
                                                ? DismissDirection.endToStart
                                                : DismissDirection.none,
                                        background: Container(
                                            alignment: Alignment.centerRight,
                                            padding: const EdgeInsets.only(right: 18),
                                            decoration: BoxDecoration(
                                                color: AppTheme.peligro,
                                                borderRadius: BorderRadius.circular(16)),
                                            child: const Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(Icons.delete_outline, color: Colors.white),
                                                  Text('Eliminar',
                                                      style: TextStyle(color: Colors.white))
                                                ])),
                                        confirmDismiss: (_) async {
                                          // El stream retira la fila, incluso si se deshace enseguida.
                                          if (miembro != null) {
                                            await eliminarActividad(context, a, miembro,
                                                deslizando: true);
                                          }
                                          return false;
                                        },
                                        child: _TarjetaActividad(a, canciones, ahora)))
                              ],
                              if (lider && esProxima && previas.isNotEmpty && lista.isNotEmpty)
                                MarcoPunteado(
                                    child: TextButton.icon(
                                        onPressed: () => _duplicar(previas),
                                        icon: const Icon(Icons.copy_outlined),
                                        label: const Text('Duplica un setlist')))
                            ]);
                      });
                }));
      });
}

class _TarjetaActividad extends StatelessWidget {
  const _TarjetaActividad(this.actividad, this.canciones, this.ahora);
  final Actividad actividad;
  final Map<String, Cancion> canciones;
  final DateTime ahora;
  @override
  Widget build(BuildContext context) {
    final a = actividad;
    final tema = Theme.of(context), c = tema.colorScheme;
    final pasada = !a.fecha.isAfter(ahora);
    final azul = azulSetlist(context);
    final fecha = a.fecha;
    final relativa = pasada ? '' : etiquetaRelativa(fecha, ahora);
    final filas = ordenPlano(a);
    final gris = c.onSurfaceVariant;
    return Opacity(
        opacity: pasada ? 0.75 : 1,
        child: Material(
            clipBehavior: Clip.antiAlias,
            color: tema.brightness == Brightness.dark ? c.surfaceContainer : c.surface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.outlineVariant)),
            child: InkWell(
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => DetalleActividadScreen(actividadId: a.id))),
                child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      Row(children: [
                        Container(
                            width: 52,
                            height: 56,
                            decoration: BoxDecoration(
                                color: pasada
                                    ? c.surfaceContainerHigh
                                    : AppTheme.colorFichaAcorde(tema.brightness),
                                borderRadius: BorderRadius.circular(12)),
                            child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(children: [
                                  Text(diasSemana[fecha.weekday - 1].substring(0, 3).toUpperCase(),
                                      style: TextStyle(
                                          color: pasada ? gris : azul,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11)),
                                  Text('${fecha.day}',
                                      style: TextStyle(
                                          color: pasada ? gris : azul,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 22))
                                ]))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.nombre,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          Text('${formatearHora(fecha)} · ${cantidadAlabanzas(filas.length)}',
                              style: TextStyle(color: gris, fontSize: 13))
                        ])),
                        if (relativa.isNotEmpty)
                          Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                              decoration: BoxDecoration(
                                  color: AppTheme.colorFichaAcorde(tema.brightness),
                                  borderRadius: BorderRadius.circular(20)),
                              child: Text(relativa,
                                  style: TextStyle(
                                      color: azul, fontWeight: FontWeight.w600, fontSize: 11)))
                      ]),
                      if (filas.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: c.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12)),
                            child: Column(
                                spacing: 6,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final (i, e) in filas.take(3).indexed)
                                    Row(children: [
                                      SizedBox(
                                          width: 24,
                                          child: Text('${i + 1}', style: TextStyle(color: gris))),
                                      Expanded(
                                          child: Text(
                                              canciones[e.cancionId]?.titulo ??
                                                  'Alabanza no disponible',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis)),
                                      if (canciones[e.cancionId] case final cancion?)
                                        Text(transponerTono(cancion.tonoOriginal, e.tonoAsignado),
                                            style:
                                                TextStyle(fontWeight: FontWeight.w800, color: azul))
                                    ]),
                                  if (filas.length > 3)
                                    Text('+${filas.length - 3} más', style: TextStyle(color: gris))
                                ]))
                      ]
                    ])))));
  }
}
