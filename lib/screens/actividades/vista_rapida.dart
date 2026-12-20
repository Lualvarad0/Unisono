import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/actividad.dart';
import '../../models/cancion.dart';
import '../../models/ritmo.dart';
import '../../models/artista.dart';
import '../../core/firestore/repositorio.dart';
import '../../repositories/nota_repository.dart';
import '../../services/chordpro/chordpro_parser.dart';
import '../contenido/detalle_alabanza_screen.dart';
import 'actividad_utils.dart';
import 'componentes_setlist.dart';

import '../contenido/cancion_utils.dart';
import '../../models/chordpro/chordpro_modelo.dart';

enum AccionRapida { elegir, editar, quitar }

final _verso = RegExp(r'^Verso(?:\s+\d+)?$', caseSensitive: false);

String estructura(CancionChordPro contenido, String? parte) {
  final lineas = <String>[];
  for (final b in armarBloques(contenido)) {
    final s = switch (b) {
      BloqueSeccion() => b.seccion,
      BloqueSeccionVacia() => b.seccion,
      BloqueRepeticion() => b.seccion
    };
    if (s.parte != parte) continue;
    // LaCuerda puede dejar versos vacíos con números globales entre partes.
    // Conservamos marcadores musicales explícitos, como Intro o Interludio.
    if (parte != null &&
        b is BloqueSeccionVacia &&
        (s.etiqueta.trim().isEmpty || _verso.hasMatch(s.etiqueta.trim()))) {
      continue;
    }
    final texto = s.etiqueta.isEmpty ? 'Verso' : s.etiqueta;
    if (b is BloqueRepeticion && b.consecutivas != null && lineas.isNotEmpty) {
      lineas.last = '$texto ×${b.consecutivas}';
    } else {
      lineas.add(texto);
    }
  }
  return lineas.join(' · ');
}

Future<AccionRapida?> vistaRapida(
    BuildContext context, Cancion c, List<Ritmo> ritmos, List<Actividad> anteriores,
    {bool soloLectura = false,
    bool seleccion = false,
    bool disponible = true,
    int tono = 0}) async {
  final artistas = context.read<Repositorio<Artista>?>();
  final notas = context.read<NotaRepository?>();
  final contenido = ChordProParser.parse(c.contenidoChordPro);
  final letra = contenido.secciones
      .expand((s) => s.lineas)
      .map((l) => l.soloLetra.trim())
      .where((l) => l.isNotEmpty)
      .firstOrNull;
  final genero = ritmos.where((r) => r.id == c.ritmoId).firstOrNull?.nombre;
  final dias = diasDesdeUltimoUso(c.id, anteriores);
  final nav = Navigator.of(context);
  final origen = context.findRenderObject();
  final rect = origen is RenderBox && origen.hasSize
      ? origen.localToGlobal(Offset.zero) & origen.size
      : null;
  final resultado = await showDialog<String>(
      context: nav.context,
      useSafeArea: false,
      builder: (ctx) {
        final tema = Theme.of(ctx);
        final oscuro = tema.brightness == Brightness.dark;
        Widget titulo(String t) => Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800)));
        Widget accion(String nombre, String valor, {bool activo = true}) => TextButton(
            onPressed: activo ? () => Navigator.pop(ctx, valor) : null,
            style: TextButton.styleFrom(
                foregroundColor: valor == 'quitar' ? tema.colorScheme.error : azulSetlist(ctx)),
            child: Text(nombre));
        return Stack(alignment: Alignment.center, children: [
          if (rect != null)
            Positioned.fromRect(
                rect: rect,
                child: IgnorePointer(
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: azulSetlist(ctx), width: 2))))),
          SafeArea(
              child: Dialog(
                  insetPadding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.titulo,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                            StreamBuilder(
                                stream: artistas?.watchAll(),
                                builder: (_, s) {
                                  final artista =
                                      s.data?.where((a) => a.id == c.artistaId).firstOrNull?.nombre;
                                  return Text([
                                    if (artista != null) artista,
                                    if (genero != null) genero,
                                    if (c.bpm != null) '${c.bpm} bpm',
                                    if (c.compas != null) c.compas
                                  ].join(' · '));
                                }),
                            Wrap(spacing: 6, children: [
                              Chip(label: Text('Original ${c.tonoOriginal}')),
                              if (contenido.esMedley)
                                Chip(label: Text('Medley · ${contenido.partes.length} canciones')),
                              Chip(
                                  label: Text(dias == null
                                      ? 'Nunca en un setlist'
                                      : 'Última vez: ${hace(dias)}'))
                            ]),
                            titulo('Estructura'),
                            for (final parte
                                in contenido.esMedley ? contenido.partes : <String?>[null])
                              Text([if (parte != null) parte, estructura(contenido, parte)]
                                  .join(' · ')),
                            if (letra != null) ...[titulo('Empieza así'), Text(letra)],
                            StreamBuilder(
                                stream: notas?.watchAll(),
                                builder: (_, s) {
                                  final lista = s.data
                                          ?.where((n) => n.compartida && n.cancionId == c.id)
                                          .toList() ??
                                      [];
                                  return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        titulo('Notas del equipo · ${lista.length}'),
                                        if (lista.isNotEmpty)
                                          Container(
                                              padding: const EdgeInsets.all(10),
                                              color: Color(oscuro ? 0xff33270f : 0xfffff4e0),
                                              child: Text(lista.first.texto,
                                                  maxLines: 3,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      color:
                                                          Color(oscuro ? 0xfff2b65a : 0xff5a3a00))))
                                      ]);
                                }),
                            Wrap(children: [
                              accion('Abrir', 'abrir'),
                              if (!soloLectura)
                                if (seleccion)
                                  accion('Elegir', 'elegir', activo: disponible)
                                else ...[
                                  accion('Cambiar tono', 'editar'),
                                  accion('Quitar', 'quitar')
                                ]
                            ])
                          ]))))
        ]);
      });
  if (resultado == 'abrir' && nav.mounted) {
    await nav.push(MaterialPageRoute(
        builder: (_) => DetalleAlabanzaScreen(cancionId: c.id, semitonosIniciales: tono)));
  }
  return AccionRapida.values.where((a) => a.name == resultado).firstOrNull;
}

String hace(int dias) => dias == 0
    ? 'hoy'
    : dias < 7
        ? 'hace $dias ${dias == 1 ? "día" : "días"}'
        : 'hace ${dias ~/ 7} ${dias < 14 ? "semana" : "semanas"}';
