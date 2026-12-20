import 'package:flutter/material.dart';
import '../../models/actividad.dart';
import '../../models/cancion.dart';
import '../../models/bloque_setlist.dart';
import '../../models/miembro.dart';
import '../../models/ritmo.dart';
import '../../models/setlist_entry.dart';
import 'borrador_setlist.dart';
import 'actividad_utils.dart';
import 'componentes_setlist.dart';

import '../../widgets/selector_tonalidad.dart';
import 'vista_rapida.dart';

/// Un mismo catálogo para el formulario y las asignaciones del detalle.
class CatalogoSetlist {
  const CatalogoSetlist(this.canciones, this.miembros, this.ritmos, this.anteriores);
  final List<Cancion> canciones;
  final List<Miembro> miembros;
  final List<Ritmo> ritmos;
  final List<Actividad> anteriores;
  Cancion? buscar(String id) => canciones.where((c) => c.id == id).firstOrNull;
  Future<void> abrir(BuildContext context, BorradorSetlist datos, VoidCallback cambiar,
      {BloqueSetlist? bloque, int? indice}) async {
    await showModalBottomSheet<void>(
        context: Navigator.of(context).context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92),
        builder: (_) => TemaSetlist(child: _Entrada(this, datos, cambiar, bloque, indice)));
  }
}

class _Entrada extends StatefulWidget {
  const _Entrada(this.catalogo, this.datos, this.cambiar, this.bloque, this.indice);
  final CatalogoSetlist catalogo;
  final BorradorSetlist datos;
  final VoidCallback cambiar;
  final BloqueSetlist? bloque;
  final int? indice;
  @override
  State<_Entrada> createState() => _EntradaState();
}

class _EntradaState extends State<_Entrada> {
  CatalogoSetlist get cat => widget.catalogo;
  BorradorSetlist get datos => widget.datos;
  bool get edita => widget.indice != null;
  late final original = edita ? datos.filas[widget.bloque!.id]![widget.indice!] : null;
  late Cancion? elegida = edita ? cat.buscar(original!.cancionId) : null;
  late String cantante = original?.cantanteId ?? '';
  late int tono = original?.tonoAsignado ?? 0;
  late bool filtro = widget.bloque?.ritmoIds.isNotEmpty ?? false;
  bool? unir;
  final consulta = TextEditingController();
  final scroll = ScrollController();
  String? aviso;
  late final usos = {for (final c in cat.canciones) c.id: diasDesdeUltimoUso(c.id, cat.anteriores)};
  BloqueSetlist get destino {
    final sugerido = elegida == null ? null : bloqueSugerido(elegida!, datos.ordenados);
    return widget.bloque ??
        datos.bloques.where((b) => b.id == sugerido).firstOrNull ??
        datos.bloques.first;
  }

  int get posicion => widget.indice ?? datos.filas[destino.id]!.length;
  SetlistEntry? get anterior => posicion == 0 ? null : datos.filas[destino.id]![posicion - 1];
  bool get enlace =>
      unir ??
      (edita
          ? anterior?.enganchadaConSiguiente ?? false
          : destino.nombre.toLowerCase() == 'cumbias');
  @override
  void dispose() {
    scroll.dispose();
    consulta.dispose();
    super.dispose();
  }

  void elegir(Cancion c) {
    setState(() {
      elegida = c;
      tono = 0;
      aviso = null;
    });
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void guardar(bool otra) {
    final id = destino.id;
    final grupo = datos.filas[id]!;
    final i = posicion;
    final enganchar = enlace;
    if (i > 0) grupo[i - 1] = grupo[i - 1].copyWith(enganchadaConSiguiente: enganchar);
    if (edita) {
      grupo[i] = original!.copyWith(cantanteId: cantante, tonoAsignado: tono);
    } else {
      grupo.add(SetlistEntry(
          cancionId: elegida!.id,
          bloqueId: id,
          orden: i,
          cantanteId: cantante,
          tonoAsignado: tono));
    }
    widget.cambiar();
    if (!otra) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      elegida = null;
      consulta.clear();
      tono = 0;
      aviso = 'Agregada';
    });
    scroll.jumpTo(0);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => aviso = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bloque;
    final c = elegida;
    final genero = b == null ? 'el repertorio' : filtrosBloque(b, cat.ritmos);
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final ocupadas = datos.entradas.map((e) => e.cancionId).toSet();
    final opciones = cat.miembros.where((m) => m.roles.any((r) => r != RolMiembro.musico)).toList();
    final voces = opciones.isEmpty ? cat.miembros : opciones;
    final previo = c == null || cantante.isEmpty
        ? null
        : ultimoTonoDe(cancionId: c.id, cantanteId: cantante, anteriores: cat.anteriores);
    final resultados = cat.canciones
        .where((x) =>
            (!filtro || b!.ritmoIds.contains(x.ritmoId)) &&
            x.titulo.toLowerCase().contains(consulta.text.trim().toLowerCase()))
        .toList();
    Widget ficha(String id, String nombre) => ChoiceChip(
        label: Text(nombre),
        selected: cantante == id,
        onSelected: (_) => setState(() => cantante = id));
    Widget fila(Cancion x) {
      final usada = ocupadas.contains(x.id);
      final sel = x == c;
      final dias = usos[x.id];
      final ritmo = cat.ritmos.where((r) => r.id == x.ritmoId).firstOrNull?.nombre ?? 'Sin género';
      return Builder(
          builder: (ctx) => Card(
              margin: const EdgeInsets.symmetric(vertical: 4),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                      width: sel ? 2 : 1, color: sel ? colores.primary : colores.outlineVariant)),
              child: InkWell(
                  onTap: usada ? null : () => elegir(x),
                  onLongPress: () async {
                    final a = await vistaRapida(ctx, x, cat.ritmos, cat.anteriores,
                        seleccion: true, disponible: !usada);
                    if (mounted && a == AccionRapida.elegir) elegir(x);
                  },
                  child: Opacity(
                      opacity: usada ? 0.6 : 1,
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                    color: colores.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(10)),
                                child: Text(x.tonoOriginal,
                                    style: TextStyle(
                                        color: azulSetlist(context), fontWeight: FontWeight.bold))),
                            const SizedBox(width: 10),
                            Expanded(
                                child:
                                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(x.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                  usada
                                      ? 'Ya está en este setlist'
                                      : '$ritmo · Original ${x.tonoOriginal} · ${dias == null ? "nunca en un setlist" : "cantada ${hace(dias)}"}',
                                  style: tema.textTheme.bodySmall)
                            ])),
                            if (sel) Icon(Icons.check, color: colores.primary)
                          ]))))));
    }

    return SafeArea(
        top: false,
        child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      controller: scroll,
                      children: [
                    Row(children: [
                      if (b != null) ...[PuntoBloque(b, cat.ritmos), const SizedBox(width: 8)],
                      Expanded(
                          child: Text(
                              edita
                                  ? 'Editar alabanza'
                                  : b == null
                                      ? 'Agregar al setlist'
                                      : 'Agregar a ${b.nombre}',
                              style: tema.textTheme.titleLarge))
                    ]),
                    if (edita)
                      Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 6),
                          child: Text(c?.titulo ?? 'Alabanza no disponible',
                              style: tema.textTheme.bodyLarge
                                  ?.copyWith(color: colores.onSurfaceVariant)))
                    else ...[
                      if (filtro) const Text('Mostrando solo el género del bloque'),
                      const SizedBox(height: 12),
                      TextField(
                          controller: consulta,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: 'Buscar en ${filtro ? genero : "el repertorio"}')),
                      if (b != null && b.ritmoIds.isNotEmpty)
                        Wrap(spacing: 6, children: [
                          ChoiceChip(
                              label: Text(genero),
                              selected: filtro,
                              onSelected: (_) => setState(() => filtro = true)),
                          ChoiceChip(
                              label: const Text('Ver todo el repertorio'),
                              selected: !filtro,
                              onSelected: (_) => setState(() => filtro = false))
                        ]),
                      if (resultados.isEmpty) const Text('No hay coincidencias'),
                      ConstrainedBox(
                          constraints:
                              BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .28),
                          child: ListView.builder(
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                              primary: false,
                              itemCount: resultados.length,
                              itemBuilder: (_, i) => fila(resultados[i])))
                    ],
                    const SizedBox(height: 12),
                    Text('¿Quién canta?', style: tema.textTheme.titleMedium),
                    Wrap(spacing: 6, children: [
                      ficha('', 'Sin asignar'),
                      for (final m in voces) ficha(m.id, m.nombreCompleto)
                    ]),
                    if (c != null) ...[
                      const SizedBox(height: 12),
                      Text('Tono para este día', style: tema.textTheme.titleMedium),
                      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(
                            'Original ${c.tonoOriginal} · ${tono >= 0 ? "+" : ""}$tono ${tono.abs() == 1 ? "semitono" : "semitonos"}'),
                        SelectorTonalidad(
                            tamanoBoton: 44,
                            tono: transponerTono(c.tonoOriginal, tono),
                            onBajar: () => setState(() => tono--),
                            onSubir: () => setState(() => tono++))
                      ]),
                      if (previo != null)
                        TextButton(
                            onPressed: () => setState(() => tono = previo),
                            child: Text(
                                'Usar el tono de la última vez que ${cat.miembros.where((m) => m.id == cantante).firstOrNull?.nombre ?? "el cantante"} la cantó (${transponerTono(c.tonoOriginal, previo)})')),
                      if (anterior != null)
                        SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                                'Enganchar con la anterior (${cat.buscar(anterior!.cancionId)?.titulo ?? "Sin título"})'),
                            value: enlace,
                            onChanged: (v) => setState(() => unir = v))
                    ],
                  ])),
              const SizedBox(height: 16),
              if (aviso != null) Semantics(liveRegion: true, child: Chip(label: Text(aviso!))),
              Row(children: [
                Expanded(
                    child: TextButton(
                        onPressed: edita
                            ? () => Navigator.pop(context)
                            : c == null
                                ? null
                                : () => guardar(true),
                        child: Text(edita ? 'Cancelar' : 'Agregar y otra'))),
                Expanded(
                    child: FilledButton(
                        onPressed: c == null ? null : () => guardar(false),
                        child: Text(edita ? 'Guardar' : 'Agregar')))
              ])
            ])));
  }
}
