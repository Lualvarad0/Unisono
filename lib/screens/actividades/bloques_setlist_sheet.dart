import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/firestore/repositorio.dart';
import '../../core/theme/app_theme.dart';
import '../../models/bloque_setlist.dart';
import '../../models/ritmo.dart';
import '../../widgets/acciones_dialogo.dart';
import '../../widgets/dialogo_unisono.dart';
import '../../widgets/toast_unisono.dart';
import 'borrador_setlist.dart';
import 'componentes_setlist.dart';

enum AccionBloque { renombrar, generos, quitar }

class MenuBloque extends StatelessWidget {
  const MenuBloque({super.key, required this.elegir});
  final ValueChanged<AccionBloque> elegir;
  @override
  Widget build(BuildContext context) => PopupMenuButton<AccionBloque>(
      tooltip: 'Opciones del bloque',
      onSelected: elegir,
      itemBuilder: (_) => [
            const PopupMenuItem(value: AccionBloque.renombrar, child: Text('Renombrar')),
            const PopupMenuItem(value: AccionBloque.generos, child: Text('Cambiar géneros')),
            PopupMenuItem(
                value: AccionBloque.quitar,
                child: Text('Quitar bloque',
                    style: TextStyle(color: ColoresAviso.of(context).peligroTexto)))
          ]);
}

Future<String?> _nombre(BuildContext context, String titulo, [String inicial = '']) {
  var valor = inicial;
  return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, cambiar) => AlertDialog(
                  scrollable: true,
                  title: EncabezadoDialogo(titulo),
                  content: TextFormField(
                      autofocus: true,
                      initialValue: inicial,
                      decoration: const InputDecoration(labelText: 'Nombre'),
                      onChanged: (s) => cambiar(() => valor = s.trim())),
                  actions: [
                    AccionesDialogo(
                        textoSecundario: 'Cancelar',
                        onSecundario: () => Navigator.pop(ctx),
                        textoPrimario: 'Guardar',
                        onPrimario: valor.isEmpty ? null : () => Navigator.pop(ctx, valor))
                  ])));
}

Future<BloqueSetlist?> editarBloque(BuildContext context, List<Ritmo> ritmos,
    {BloqueSetlist? existente, int orden = 0}) {
  var nombre = existente?.nombre ?? '';
  final ids = {...?existente?.ritmoIds};
  return showModalBottomSheet<BloqueSetlist>(
      context: Navigator.of(context).context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => TemaSetlist(
          child: StatefulBuilder(
              builder: (ctx, cambiar) => SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(existente == null ? 'Nuevo bloque' : 'Cambiar géneros',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 16),
                    TextFormField(
                        initialValue: nombre,
                        decoration: const InputDecoration(labelText: 'Nombre'),
                        onChanged: (s) => cambiar(() => nombre = s.trim())),
                    const SizedBox(height: 16),
                    const Text('¿Qué géneros entran?',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    Wrap(spacing: 6, children: [
                      FilterChip(
                          label: const Text('Todos'),
                          selected: ids.isEmpty,
                          onSelected: (_) => cambiar(ids.clear)),
                      for (final r in ritmos)
                        FilterChip(
                            label: Text(r.nombre),
                            selected: ids.contains(r.id),
                            onSelected: (si) => cambiar(() {
                                  if (si) {
                                    ids.add(r.id);
                                  } else {
                                    ids.remove(r.id);
                                  }
                                }))
                    ]),
                    const SizedBox(height: 16),
                    AccionesDialogo(
                        textoSecundario: 'Cancelar',
                        onSecundario: () => Navigator.pop(ctx),
                        textoPrimario: existente == null ? 'Agregar bloque' : 'Listo',
                        onPrimario: nombre.isEmpty
                            ? null
                            : () => Navigator.pop(
                                ctx,
                                BloqueSetlist(
                                    id: existente?.id ?? BloqueSetlist.nuevoId(),
                                    nombre: nombre,
                                    orden: existente?.orden ?? orden,
                                    ritmoIds: ids.toList(),
                                    color: existente?.color)))
                  ])))));
}

Future<bool> modificarBloque(BuildContext context, BorradorSetlist datos, BloqueSetlist b,
    List<Ritmo> ritmos, AccionBloque accion) async {
  switch (accion) {
    case AccionBloque.renombrar:
      final nombre = await _nombre(context, 'Renombrar bloque', b.nombre);
      if (nombre == null) return false;
      datos.bloques[datos.bloques.indexOf(b)] = b.copyWith(nombre: nombre);
    case AccionBloque.generos:
      final nuevo = await editarBloque(context, ritmos, existente: b);
      if (nuevo == null) return false;
      datos.bloques[datos.bloques.indexOf(b)] = nuevo;
    case AccionBloque.quitar:
      String? destino;
      if (datos.filas[b.id]!.isNotEmpty) {
        destino = await showModalBottomSheet<String>(
            context: context,
            showDragHandle: true,
            builder: (ctx) => SafeArea(
                    child: ListView(shrinkWrap: true, children: [
                  ListTile(
                      title: Text('Quitar “${b.nombre}”'),
                      subtitle: const Text('¿Qué quieres hacer con sus alabanzas?')),
                  for (final otro in datos.bloques.where((e) => e.id != b.id))
                    ListTile(
                        leading: const Icon(Icons.drive_file_move_outline),
                        title: Text('Mover a ${otro.nombre}'),
                        onTap: () => Navigator.pop(ctx, otro.id)),
                  ListTile(
                      leading: const Icon(Icons.remove_circle_outline),
                      title: const Text('Quitarlas de este setlist'),
                      onTap: () => Navigator.pop(ctx, '')),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar'))
                ])));
        if (destino == null) return false;
      }
      datos.quitarBloque(b, destino: destino == '' ? null : destino);
  }
  return true;
}

typedef ResultadoBloques = ({BorradorSetlist datos, PlantillaSetlist? plantilla});

class BloquesSetlistSheet extends StatefulWidget {
  const BloquesSetlistSheet(
      {super.key,
      required this.datos,
      required this.ritmos,
      required this.plantillas,
      this.plantilla});
  final BorradorSetlist datos;
  final List<Ritmo> ritmos;
  final List<PlantillaSetlist> plantillas;
  final PlantillaSetlist? plantilla;
  @override
  State<BloquesSetlistSheet> createState() => _BloquesSetlistSheetState();
}

class _BloquesSetlistSheetState extends State<BloquesSetlistSheet> {
  late final datos = widget.datos.copia();
  late PlantillaSetlist? plantilla = widget.plantilla;
  bool guardando = false;
  Future<void> _guardar() async {
    final nombre = await _nombre(context, 'Guardar plantilla');
    if (nombre == null || !mounted) return;
    setState(() => guardando = true);
    try {
      final p =
          PlantillaSetlist(id: BloqueSetlist.nuevoId(), nombre: nombre, bloques: datos.ordenados);
      await context.read<Repositorio<PlantillaSetlist>>().crear(p, id: p.id);
      if (!mounted) return;
      setState(() {
        plantilla = p;
        widget.plantillas.add(p);
      });
      mostrarToast(context, 'Plantilla guardada', tipo: TipoToast.exito);
    } catch (_) {
      if (mounted) mostrarToast(context, 'No se pudo guardar la plantilla', tipo: TipoToast.error);
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  Future<void> _usar() async {
    final p = await showModalBottomSheet<PlantillaSetlist>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              for (final p in widget.plantillas)
                ListTile(
                    title: Text(p.nombre),
                    subtitle: Text(p.bloques.map((b) => b.nombre).join(' → ')),
                    onTap: () => Navigator.pop(ctx, p))
            ])));
    if (p != null && mounted) {
      setState(() {
        datos.aplicar(p);
        plantilla = p;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Bloques del setlist',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                const Text('Arrastra para cambiar el orden del servicio.'),
                Flexible(
                    child: ListView(shrinkWrap: true, children: [
                  ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: datos.bloques.length,
                      onReorderItem: (i, j) => setState(() => datos.ordenar(i, j)),
                      itemBuilder: (context, i) {
                        final b = datos.bloques[i];
                        return Row(key: ValueKey(b.id), children: [
                          ReorderableDragStartListener(
                              index: i,
                              child: const Tooltip(
                                  message: 'Mover bloque',
                                  child: SizedBox.square(
                                      dimension: 44, child: Icon(Icons.drag_indicator)))),
                          PuntoBloque(b, widget.ritmos),
                          const SizedBox(width: 8),
                          Expanded(
                              child:
                                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${b.nombre} · ${datos.filas[b.id]!.length}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Wrap(spacing: 4, children: [
                              for (final g in filtrosBloque(b, widget.ritmos).split(', '))
                                Chip(visualDensity: VisualDensity.compact, label: Text(g))
                            ])
                          ])),
                          MenuBloque(elegir: (accion) async {
                            if (await modificarBloque(context, datos, b, widget.ritmos, accion) &&
                                mounted) {
                              setState(() {});
                            }
                          })
                        ]);
                      }),
                  TextButton.icon(
                      onPressed: () async {
                        final b =
                            await editarBloque(context, widget.ritmos, orden: datos.bloques.length);
                        if (b != null && mounted) setState(() => datos.agregar(b));
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo bloque')),
                  const Divider(),
                  Text('Plantilla: ${plantilla?.nombre ?? "Personalizada"}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextButton(
                      onPressed: guardando || datos.bloques.isEmpty ? null : _guardar,
                      child: Text(
                          guardando ? 'Guardando…' : 'Guardar este orden como plantilla del equipo',
                          textAlign: TextAlign.center)),
                  TextButton(
                      onPressed: widget.plantillas.isEmpty ? null : _usar,
                      child: const Text('Usar plantilla…'))
                ])),
                AccionesDialogo(
                    textoSecundario: 'Cancelar',
                    onSecundario: guardando ? null : () => Navigator.pop(context),
                    textoPrimario: 'Listo',
                    onPrimario: guardando
                        ? null
                        : () => Navigator.pop(context, (datos: datos, plantilla: plantilla)))
              ])));
}
