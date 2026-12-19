import 'entrada_sheet.dart';
import 'vista_rapida.dart';
import '../../models/actividad.dart';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/bloque_setlist.dart';
import '../../models/cancion.dart';
import '../../models/miembro.dart';
import '../../models/ritmo.dart';
import '../../models/setlist_entry.dart';
import '../../services/chordpro/acorde.dart';
import '../../services/chordpro/chordpro_parser.dart';
import '../../widgets/toast_unisono.dart';
import 'actividad_utils.dart';
import 'bloques_setlist_sheet.dart';
import 'borrador_setlist.dart';
import 'componentes_setlist.dart';

typedef _Origen = ({String id, int indice});

/// El asa del bloque usa la lista reordenable. Las asas de canción
/// comparten destinos en todas las tarjetas, incluso las vacías.
class EditorBloques extends StatelessWidget {
  const EditorBloques(
      {super.key,
      this.anteriores = const [],
      required this.datos,
      required this.ritmos,
      required this.canciones,
      required this.miembros,
      required this.agregar,
      required this.cambiar});
  final List<Actividad> anteriores;
  final BorradorSetlist datos;
  void _accion(BuildContext ctx, AccionRapida? accion, String id, int i) {
    if (accion == AccionRapida.editar) {
      CatalogoSetlist(canciones, miembros, ritmos, anteriores).abrir(ctx, datos, cambiar,
          bloque: datos.bloques.firstWhere((b) => b.id == id), indice: i);
    } else if (accion == AccionRapida.quitar) {
      final grupo = datos.filas[id]!;
      final entrada = grupo[i];
      final ligado = i > 0 && grupo[i - 1].enganchadaConSiguiente;
      final sueltas = datos.mover(id, i);
      final despues = [...grupo];
      cambiar();
      mostrarToast(
          ctx,
          sueltas.isEmpty
              ? 'Alabanza quitada'
              : 'Se soltó el enganche con ${sueltas.map(_titulo).join(" y ")}',
          tipo: TipoToast.deshacer,
          textoAccion: 'Deshacer', onAccion: () {
        if (datos.filas[id] != grupo || datos.entradas.any((e) => e.cancionId == entrada.cancionId)) {
          return;
        }
        final igual = grupo.length == despues.length &&
            grupo.asMap().entries.every((par) => par.value == despues[par.key]);
        if (igual) {
          grupo.insert(i, entrada);
          if (ligado) datos.enganchar(id, i - 1);
        } else {
          grupo.add(entrada.copyWith(enganchadaConSiguiente: false));
        }
        cambiar();
      });
    }
  }

  final List<Ritmo> ritmos;
  final List<Cancion> canciones;
  final List<Miembro> miembros;
  final ValueChanged<BloqueSetlist> agregar;
  final VoidCallback cambiar;
  Cancion? _cancion(String id) => canciones.where((c) => c.id == id).firstOrNull;
  String _titulo(String id) => _cancion(id)?.titulo ?? 'Alabanza no disponible';
  String _cantante(String id) =>
      miembros.where((m) => m.id == id).firstOrNull?.nombreCompleto ?? 'Sin asignar';

  void _mover(BuildContext context, _Origen origen, {String? destino, int? posicion}) {
    final avisos = datos.mover(origen.id, origen.indice, destino: destino, posicion: posicion);
    if (avisos.isNotEmpty) {
      mostrarToast(context, 'Se soltó el enganche con ${avisos.map(_titulo).join(" y ")}');
    }
    cambiar();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: datos.bloques.length,
        onReorderItem: (i, j) {
          datos.ordenar(i, j);
          cambiar();
        },
        itemBuilder: (ctx, i) {
          final bloque = datos.bloques[i];
          final filas = datos.filas[bloque.id]!;
          final base =
              datos.bloques.take(i).fold<int>(0, (total, b) => total + datos.filas[b.id]!.length);
          return Padding(
              key: ValueKey(bloque.id),
              padding: const EdgeInsets.only(bottom: 14),
              child: DragTarget<_Origen>(
                  onAcceptWithDetails: (d) => _mover(context, d.data,
                      destino: bloque.id,
                      posicion: filas.length - (d.data.id == bloque.id ? 1 : 0)),
                  builder: (_, sobre, __) => Material(
                      color: c.surface,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                              color: sobre.isEmpty ? c.outlineVariant : c.primary,
                              width: sobre.isEmpty ? 1 : 2)),
                      child: Column(children: [
                        ColoredBox(
                            color: c.surfaceContainerHigh,
                            child: Row(children: [
                              ReorderableDragStartListener(
                                  index: i,
                                  child: const Tooltip(
                                      message: 'Mover bloque',
                                      child: SizedBox.square(
                                          dimension: 44, child: Icon(Icons.drag_indicator)))),
                              PuntoBloque(bloque, ritmos),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('${bloque.nombre.toUpperCase()} · ${filas.length}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w800, fontSize: 13)),
                                            Row(children: [
                                              Icon(Icons.filter_alt_outlined,
                                                  size: 13, color: c.onSurfaceVariant),
                                              const SizedBox(width: 3),
                                              Expanded(
                                                  child: Text(filtrosBloque(bloque, ritmos),
                                                      style: TextStyle(
                                                          fontSize: 11, color: c.onSurfaceVariant)))
                                            ])
                                          ]))),
                              IconButton(
                                  onPressed: () => agregar(bloque),
                                  tooltip: 'Agregar a ${bloque.nombre}',
                                  icon: Icon(Icons.add, color: azulSetlist(context))),
                              MenuBloque(elegir: (accion) async {
                                if (await modificarBloque(context, datos, bloque, ritmos, accion) &&
                                    context.mounted) {
                                  cambiar();
                                }
                              })
                            ])),
                        if (filas.isEmpty)
                          Padding(
                              padding: const EdgeInsets.all(12),
                              child: MarcoPunteado(
                                  child: InkWell(
                                      onTap: () => agregar(bloque),
                                      child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 14),
                                          child: Row(children: [
                                            Expanded(
                                                child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                  Text(bloque.nombre,
                                                      style: const TextStyle(
                                                          fontWeight: FontWeight.w600)),
                                                  Text('Vacío · no aparece en vivo',
                                                      style: TextStyle(
                                                          color: c.onSurfaceVariant, fontSize: 12))
                                                ])),
                                            Text('+ Agregar',
                                                style: TextStyle(
                                                    color: azulSetlist(context),
                                                    fontWeight: FontWeight.w700))
                                          ]))))),
                        for (final (j, entrada) in filas.indexed) ...[
                          _fila(context, bloque.id, j, base + j + 1, entrada),
                          if (j + 1 < filas.length)
                            _Enganche(
                                activo: entrada.enganchadaConSiguiente,
                                onTap: () {
                                  datos.enganchar(bloque.id, j);
                                  cambiar();
                                })
                        ]
                      ]))));
        });
  }

  Widget _fila(BuildContext context, String id, int i, int numero, SetlistEntry e) {
    final cancion = _cancion(e.cancionId);
    final titulo = _titulo(e.cancionId);
    final cantante = _cantante(e.cantanteId);
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final secundario = TextStyle(fontSize: 12, color: c.onSurfaceVariant);
    final origen = (id: id, indice: i);
    final contenido = cancion == null ? null : ChordProParser.parse(cancion.contenidoChordPro);
    final tono = cancion == null ? '—' : transponerTono(cancion.tonoOriginal, e.tonoAsignado);
    return DragTarget<_Origen>(
        onWillAcceptWithDetails: (_) => true,
        onAcceptWithDetails: (d) => _mover(context, d.data, destino: id, posicion: i),
        builder: (_, sobre, __) => ColoredBox(
            color: sobre.isEmpty ? Colors.transparent : AppTheme.colorFichaAcorde(tema.brightness),
            child: Row(children: [
              Draggable<_Origen>(
                  data: origen,
                  dragAnchorStrategy: pointerDragAnchorStrategy,
                  feedback: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                          width: 220,
                          padding: const EdgeInsets.all(12),
                          child: Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis))),
                  child: const Tooltip(
                      message: 'Mover alabanza',
                      child: SizedBox.square(dimension: 44, child: Icon(Icons.drag_indicator)))),
              SizedBox(width: 24, child: Text('$numero', style: secundario)),
              Expanded(
                  child: Builder(
                      builder: (ctx) => InkWell(
                          onLongPress: cancion == null
                              ? null
                              : () async {
                                  final accion = await vistaRapida(ctx, cancion, ritmos, anteriores,
                                      tono: e.tonoAsignado);
                                  if (ctx.mounted) _accion(ctx, accion, id, i);
                                },
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child:
                                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(titulo,
                                    style:
                                        const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                if (contenido != null && contenido.esMedley)
                                  for (final parte in contenido.partes)
                                    Text(
                                        '$parte · ${Acorde.parse(contenido.secciones.firstWhere((s) => s.parte == parte).tonoBase ?? cancion!.tonoOriginal).transponer(e.tonoAsignado)}',
                                        style: secundario),
                                const SizedBox(height: 4),
                                Row(children: [
                                  Icon(Icons.mic_none, size: 15, color: c.onSurfaceVariant),
                                  const SizedBox(width: 4),
                                  Expanded(child: Text(cantante, style: secundario))
                                ])
                              ]))))),
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                      color: AppTheme.colorFichaAcorde(tema.brightness),
                      borderRadius: BorderRadius.circular(14)),
                  child: Wrap(spacing: 5, children: [
                    if (e.tonoAsignado != 0 && cancion != null)
                      Text(cancion.tonoOriginal,
                          style: secundario.copyWith(decoration: TextDecoration.lineThrough)),
                    Text(tono,
                        style: TextStyle(fontWeight: FontWeight.w800, color: azulSetlist(context)))
                  ])),
              PopupMenuButton<AccionRapida>(
                  tooltip: 'Opciones de alabanza',
                  onSelected: (a) => _accion(context, a, id, i),
                  itemBuilder: (_) => [
                        PopupMenuItem(
                            enabled: cancion != null,
                            value: AccionRapida.editar,
                            child: const Text('Editar')),
                        const PopupMenuItem(value: AccionRapida.quitar, child: Text('Quitar'))
                      ])
            ])));
  }
}

class _Enganche extends StatelessWidget {
  const _Enganche({required this.activo, required this.onTap});
  final bool activo;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final oscuro = tema.brightness == Brightness.dark;
    final color =
        activo ? Color(oscuro ? 0xfff2b65a : 0xff9a5b00) : tema.colorScheme.onSurfaceVariant;
    final linea = Expanded(
        child: activo
            ? Divider(color: color)
            : Text('· · · · · · · · · · · · · ·',
                maxLines: 1, overflow: TextOverflow.clip, style: TextStyle(color: color)));
    return Semantics(
        button: true,
        toggled: activo,
        child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  linea,
                  Flexible(
                      flex: 6,
                      child: Container(
                          decoration: BoxDecoration(
                              color: activo ? Color(oscuro ? 0xff33270f : 0xfffff4e0) : null,
                              borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.link, size: 17, color: color),
                            const SizedBox(width: 5),
                            Flexible(
                                child: Text(
                                    activo
                                        ? 'Enganchadas · sin pausa'
                                        : 'Enganchar con la siguiente',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color: color, fontSize: 12, fontWeight: FontWeight.w600))),
                            if (activo) Icon(Icons.close, size: 16, color: color)
                          ]))),
                  linea
                ]))));
  }
}
