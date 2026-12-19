import 'acciones_actividad.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';
import 'package:app_alabanzas/screens/actividades/agregar_actividad_screen.dart';
import 'package:app_alabanzas/screens/contenido/detalle_alabanza_screen.dart';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/formato_fecha.dart';
import '../../models/ritmo.dart';
import '../../models/nota.dart';
import '../../repositories/nota_repository.dart';
import '../../repositories/actividad_repository.dart';
import '../../services/chordpro/chordpro_parser.dart';
import '../../services/sync_local/conexion_local_service.dart';
import '../../widgets/toast_unisono.dart';
import '../en_vivo/vista_en_vivo_screen.dart';
import 'borrador_setlist.dart';
import 'componentes_setlist.dart';
import 'entrada_sheet.dart';
import 'vista_rapida.dart';

class DetalleActividadScreen extends StatefulWidget {
  const DetalleActividadScreen({super.key, required this.actividadId});
  final String actividadId;
  @override
  State<DetalleActividadScreen> createState() => _DetalleState();
}

class _DetalleState extends State<DetalleActividadScreen> {
  late final uid = context.read<AutenticacionService>().usuarioActual?.uid;
  late final yo = uid == null ? null : context.read<MiembroRepository>().buscarPorUid(uid!);
  late final actividades = context.read<Repositorio<Actividad>>().watchAll();
  late final canciones = context.read<Repositorio<Cancion>>().watchAll();
  late final miembros = context.read<Repositorio<Miembro>>().watchAll();
  late final ritmos = context.read<Repositorio<Ritmo>>().watchAll();
  late final notas = context.read<NotaRepository?>()?.watchAll();
  @override
  Widget build(BuildContext context) => StreamBuilder(
      stream: actividades,
      builder: (ctx, s) {
        final a = s.data?.where((a) => a.id == widget.actividadId).firstOrNull;
        if (a == null) {
          return Scaffold(
              appBar: AppBar(),
              body: Center(
                  child: s.hasData || s.hasError
                      ? const Text('Actividad no disponible')
                      : const CircularProgressIndicator()));
        }
        return FutureBuilder(
            future: yo,
            builder: (_, m) => StreamBuilder(
                stream: canciones,
                builder: (_, c) => StreamBuilder(
                    stream: miembros,
                    builder: (_, equipo) => StreamBuilder(
                        stream: ritmos,
                        builder: (_, r) => StreamBuilder(
                            stream: notas,
                            builder: (_, n) {
                              final anteriores = s.data!
                                  .where((x) => x.id != a.id && x.fecha.isBefore(DateTime.now()))
                                  .toList();
                              return DetalleSetlist(
                                  actividad: a,
                                  yo: m.data,
                                  catalogo: CatalogoSetlist(
                                      c.data ?? [], equipo.data ?? [], r.data ?? [], anteriores),
                                  notas: n.data?.where((n) => n.compartida).toList() ?? []);
                            })))));
      });
}

class DetalleSetlist extends StatelessWidget {
  const DetalleSetlist(
      {super.key,
      required this.actividad,
      required this.yo,
      required this.catalogo,
      this.notas = const []});
  final Actividad actividad;
  final Miembro? yo;
  final CatalogoSetlist catalogo;
  final List<Nota> notas;
  bool get esLider => yo?.roles.contains(RolMiembro.lider) ?? false;
  Future<void> _programa(BuildContext context, bool editar) async {
    final nav = Navigator.of(context);
    final ruta = ModalRoute.of(context);
    final borrada = await nav.push<bool>(MaterialPageRoute(
        builder: (_) => editar
            ? AgregarActividadScreen(actividadExistente: actividad)
            : AgregarActividadScreen(duplicarDesde: actividad)));
    if (borrada == true && nav.mounted && ruta?.isCurrent == true) nav.pop();
  }

  Future<void> _compartir(BuildContext context) async {
    final texto = textoParaCompartir(actividad, {for (final c in catalogo.canciones) c.id: c},
        {for (final m in catalogo.miembros) m.id: m.nombre});
    try {
      if (await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(texto)}'),
          mode: LaunchMode.externalNonBrowserApplication)) {
        return;
      }
    } catch (_) {/* No hay aplicación registrada. */}
    await Clipboard.setData(ClipboardData(text: texto));
    if (context.mounted) mostrarToast(context, 'Setlist copiado');
  }

  Future<void> _vivo(BuildContext context) async {
    final id = actividad.cancionActivaId ??
        (esLider ? ordenPlano(actividad).firstOrNull?.cancionId : null);
    if (id == null) return;
    try {
      if (esLider && !actividad.enVivo) {
        final conexion = context.read<ConexionLocalService>();
        await context.read<ActividadRepository>().iniciarServicio(actividad.id, id);
        await conexion
            .transmitir(EstadoEnVivoLocal(actividadId: actividad.id, cancionActivaId: id));
      }
      if (context.mounted) {
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) =>
                    VistaEnVivoScreen(actividadId: actividad.id, cancionId: id, esLider: esLider)));
      }
    } catch (_) {
      if (context.mounted) {
        mostrarToast(context, 'No se pudo abrir el servicio', tipo: TipoToast.error);
      }
    }
  }

  Future<void> _entrada(BuildContext context, SetlistEntry e, {bool quitar = false}) async {
    final d = BorradorSetlist.desde(actividad);
    final b = d.bloques.firstWhere((b) => b.id == e.bloqueId);
    final i = d.filas[b.id]!.indexOf(e);
    if (!quitar && catalogo.buscar(e.cancionId) == null) {
      mostrarToast(context, 'Esta alabanza no está disponible en el repertorio');
      return;
    }
    final repo = context.read<ActividadRepository>();
    final nav = Navigator.of(context);
    var aceptar = false;
    final sueltas = <String>[];
    if (quitar) {
      sueltas.addAll(d.mover(b.id, i));
      aceptar = true;
    } else {
      await catalogo.abrir(context, d, () => aceptar = true, bloque: b, indice: i);
    }
    if (!aceptar) return;
    final nueva = actividad.copyWith(bloques: d.ordenados, setlist: d.entradas);
    Future<bool> aplicar(Actividad antes, Actividad despues) async {
      try {
        await repo.cambiarEntradas(antes, despues);
        return true;
      } catch (_) {
        if (nav.mounted) {
          mostrarToast(
              nav.context, 'No se pudo actualizar. Revisa el setlist e inténtalo de nuevo.',
              tipo: TipoToast.error);
        }
        return false;
      }
    }

    if (await aplicar(actividad, nueva) && quitar && nav.mounted) {
      mostrarToast(
          nav.context,
          sueltas.isEmpty
              ? 'Alabanza quitada'
              : 'Se soltó el enganche con ${sueltas.map((id) => catalogo.buscar(id)?.titulo ?? "otra alabanza").join(" y ")}',
          tipo: TipoToast.deshacer,
          textoAccion: 'Deshacer',
          onAccion: () => aplicar(nueva, actividad));
    }
  }

  @override
  Widget build(BuildContext context) => TemaSetlist(child: Builder(builder: _contenido));
  Widget _contenido(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final azul = azulSetlist(context);
    final oscuro = tema.brightness == Brightness.dark;
    final ambar = Color(oscuro ? 0xfff2b65a : 0xff9a5b00);
    final fecha = actividad.fecha;
    final pasada = !fecha.isAfter(DateTime.now());
    final etiqueta = pasada ? 'Ya pasó' : etiquetaRelativa(fecha);
    final entradas = ordenPlano(actividad);
    final faltan = entradas.where((e) => e.cantanteId.isEmpty);
    final equipo = catalogo.miembros.where((m) => entradas.any((e) => e.cantanteId == m.id));
    final contenidos = {
      for (final e in entradas)
        if (catalogo.buscar(e.cancionId) != null)
          e.cancionId: ChordProParser.parse(catalogo.buscar(e.cancionId)!.contenidoChordPro)
    };
    final colorFecha = pasada ? colores.onSurfaceVariant : azul;
    Widget cifra(String valor, String etiqueta) => Expanded(
        child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
            decoration: BoxDecoration(
                color: colores.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text(valor,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(etiqueta,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: colores.onSurfaceVariant))
            ])));
    Widget fila(int numero, SetlistEntry e) {
      final c = catalogo.buscar(e.cancionId);
      final contenido = contenidos[e.cancionId];
      final cantante = catalogo.miembros.where((m) => m.id == e.cantanteId).firstOrNull;
      final cantidad = notas.where((n) => n.cancionId == e.cancionId).length;
      return Builder(
          builder: (ctx) => InkWell(
              onTap: c == null
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => DetalleAlabanzaScreen(
                              cancionId: c.id, semitonosIniciales: e.tonoAsignado))),
              onLongPress: c == null
                  ? null
                  : () async {
                      final accion = await vistaRapida(ctx, c, catalogo.ritmos, catalogo.anteriores,
                          tono: e.tonoAsignado, soloLectura: !esLider);
                      if (context.mounted && accion != null && esLider) {
                        await _entrada(context, e, quitar: accion == AccionRapida.quitar);
                      }
                    },
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(radius: 13, child: FittedBox(child: Text('$numero'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c?.titulo ?? 'Alabanza no disponible',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      if (contenido != null && c != null)
                        for (final parte in contenido.partes)
                          Text('$parte · ${tonoParte(contenido, parte, c, e.tonoAsignado)}',
                              style: tema.textTheme.bodySmall),
                      InkWell(
                          onTap:
                              e.cantanteId.isEmpty && c != null ? () => _entrada(context, e) : null,
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Row(children: [
                                Icon(Icons.mic_none,
                                    size: 16, color: e.cantanteId.isEmpty ? ambar : null),
                                Expanded(
                                    child: Text(
                                        e.cantanteId.isEmpty
                                            ? 'Asignar cantante'
                                            : cantante?.nombreCompleto ?? 'Miembro no disponible',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight:
                                                e.cantanteId.isEmpty ? FontWeight.w700 : null,
                                            color: e.cantanteId.isEmpty
                                                ? ambar
                                                : colores.onSurfaceVariant)))
                              ]))),
                      if (cantidad > 0)
                        Row(children: [
                          const Icon(Icons.sticky_note_2_outlined, size: 16),
                          Text(' $cantidad')
                        ])
                    ])),
                    if (c != null)
                      Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                              color: AppTheme.colorFichaAcorde(tema.brightness),
                              borderRadius: BorderRadius.circular(12)),
                          child: Column(children: [
                            if (e.tonoAsignado != 0)
                              Text(c.tonoOriginal,
                                  style: const TextStyle(
                                      decoration: TextDecoration.lineThrough, fontSize: 12)),
                            Text(transponerTono(c.tonoOriginal, e.tonoAsignado),
                                style: TextStyle(color: azul, fontWeight: FontWeight.bold))
                          ]))
                  ]))));
    }

    final estilo = OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 5));
    final yo = this.yo;
    return Scaffold(
        appBar: AppBar(actions: [
          IconButton(
              tooltip: 'Compartir',
              onPressed: () => _compartir(context),
              icon: const Icon(Icons.share_outlined)),
          if (yo != null && (esLider || puedeEliminarActividades(yo)))
            PopupMenuButton<String>(
                onSelected: (accion) async {
                  final nav = Navigator.of(context);
                  final ruta = ModalRoute.of(context);
                  if (accion == 'eliminar') {
                    if (await eliminarActividad(context, actividad, yo) &&
                        nav.mounted &&
                        ruta?.isCurrent == true) {
                      nav.pop();
                    }
                    return;
                  }
                  await _programa(context, accion == 'editar');
                },
                itemBuilder: (_) => [
                      if (esLider) ...[
                        const PopupMenuItem(value: 'editar', child: Text('Editar')),
                        const PopupMenuItem(value: 'duplicar', child: Text('Duplicar')),
                        const PopupMenuDivider()
                      ],
                      if (puedeEliminarActividades(yo))
                        PopupMenuItem(
                            enabled: !actividad.enVivo,
                            value: 'eliminar',
                            child: Text('Eliminar actividad',
                                style: TextStyle(
                                    color: actividad.enVivo
                                        ? tema.disabledColor
                                        : ColoresAviso.of(context).peligroTexto)))
                    ])
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Container(
                width: 64,
                height: 70,
                decoration: BoxDecoration(
                    color: pasada
                        ? colores.surfaceContainerHigh
                        : AppTheme.colorFichaAcorde(tema.brightness),
                    borderRadius: BorderRadius.circular(16)),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: DefaultTextStyle(
                        style:
                            TextStyle(color: colorFecha, fontWeight: FontWeight.w800, fontSize: 12),
                        child: Column(children: [
                          Text(diasSemana[fecha.weekday - 1].substring(0, 3).toUpperCase()),
                          Text('${fecha.day}', style: const TextStyle(fontSize: 28)),
                          Text(meses[fecha.month - 1].substring(0, 3).toUpperCase(),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))
                        ])))),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(actividad.nombre,
                  style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800, color: colores.onSurface)),
              Wrap(spacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Icon(Icons.schedule, size: 16),
                Text(formatearHora(fecha), style: TextStyle(color: colores.onSurfaceVariant)),
                if (etiqueta.isNotEmpty)
                  Container(
                      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                      decoration: BoxDecoration(
                          color: colores.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(16)),
                      child: Text(etiqueta, style: TextStyle(color: colorFecha, fontSize: 12)))
              ])
            ]))
          ]),
          const SizedBox(height: 16),
          IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
            cifra('${entradas.length}', 'alabanzas'),
            cifra('≈ ${minutosEstimados(actividad, contenidos)}', 'minutos'),
            cifra('${entradas.length - faltan.length} de ${entradas.length}', 'con cantante')
          ])),
          if (faltan.isNotEmpty)
            Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Color(oscuro ? 0xff33270f : 0xfffff4e0),
                    borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(Icons.warning_amber, color: ambar),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text.rich(
                          TextSpan(children: [
                            const TextSpan(
                                text: 'Falta asignar cantante',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            TextSpan(text: ' a ${cantidadAlabanzas(faltan.length)}.')
                          ]),
                          style: TextStyle(color: Color(oscuro ? 0xfff2b65a : 0xff5a3a00)))),
                  TextButton(
                      onPressed: () => _entrada(context, faltan.first),
                      style: TextButton.styleFrom(foregroundColor: ambar),
                      child: const Text('Asignar'))
                ])),
          const SizedBox(height: 16),
          if (pasada)
            OutlinedButton(
                onPressed: () => _programa(context, false),
                child: const Text('Duplicar para un nuevo servicio'))
          else
            Row(spacing: 8, children: [
              if (esLider) ...[
                Expanded(
                    flex: 5,
                    child: OutlinedButton.icon(
                        style: estilo,
                        onPressed: () => _programa(context, true),
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Editar'))),
                Expanded(
                    flex: 7,
                    child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 4)),
                        onPressed: entradas.isEmpty ? null : () => _vivo(context),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Iniciar en vivo', textAlign: TextAlign.center)))
              ] else
                Expanded(
                    child: OutlinedButton(
                        style: estilo,
                        onPressed: actividad.enVivo ? () => _vivo(context) : null,
                        child: const Text('Ver en vivo')))
            ]),
          const SizedBox(height: 20),
          const Text('SETLIST', style: TextStyle(fontWeight: FontWeight.w800)),
          if (entradas.isEmpty) const Text('Todavía no se cargó el setlist.'),
          for (final b in actividad.bloquesOrdenados)
            if (entradas.any((e) => e.bloqueId == b.id))
              Card(
                  clipBehavior: Clip.antiAlias,
                  margin: const EdgeInsets.only(top: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: colores.outlineVariant)),
                  child: Column(children: [
                    Container(
                        color: colores.surfaceContainerHigh,
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          PuntoBloque(b, catalogo.ritmos),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(b.nombre.toUpperCase(),
                                  style: const TextStyle(fontWeight: FontWeight.w800)))
                        ])),
                    for (final (i, e) in entradas.indexed)
                      if (e.bloqueId == b.id) ...[
                        fila(i + 1, e),
                        if (e.enganchadaConSiguiente &&
                            i + 1 < entradas.length &&
                            entradas[i + 1].bloqueId == b.id)
                          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.link, color: ambar),
                            Text(' sin pausa', style: TextStyle(color: ambar))
                          ])
                      ]
                  ])),
          // TODO: incorporar la confirmación de asistencia cuando exista en el equipo.
          Card(
              color: colores.surfaceContainerHigh,
              margin: const EdgeInsets.only(top: 20),
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('¿Quiénes están?', style: TextStyle(fontWeight: FontWeight.bold)),
                    for (final m in equipo)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                              radius: 16,
                              child: Text(m.nombreCompleto
                                  .trim()
                                  .split(RegExp(r'\s+'))
                                  .where((x) => x.isNotEmpty)
                                  .take(2)
                                  .map((x) => x.characters.first)
                                  .join()
                                  .toUpperCase())),
                          title: Text([m.nombreCompleto, if (m.instrumento != null) m.instrumento!]
                              .join(' · '))),
                    const Text('Se llena con quienes tienen alabanzas asignadas.',
                        style: TextStyle(fontSize: 12))
                  ])))
        ]));
  }
}
