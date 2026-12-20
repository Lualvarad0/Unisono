import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/nota.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/repositories/favorita_repository.dart';
import 'package:app_alabanzas/repositories/nota_repository.dart';
import 'package:app_alabanzas/screens/contenido/agregar_alabanza_screen.dart';
import 'package:app_alabanzas/screens/contenido/cancion_utils.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/chordpro/chordpro_modelo.dart';
import 'package:app_alabanzas/screens/notas/agregar_nota_screen.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/widgets/linea_chordpro_widget.dart';
import 'package:app_alabanzas/widgets/selector_tonalidad.dart';
import 'package:app_alabanzas/services/chordpro/acorde.dart';

part 'vista_medley.dart';

/// Notas cromáticas en orden, para el selector de tonalidad — un mapeo
/// chico y local a esta pantalla, no una regla de negocio del parser.
const _escalaCromatica = [
  'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B', //
];

/// Pantalla 8: letra + acordes de una canción, ya parseados por secciones,
/// con las notas del equipo intercaladas donde corresponden y un selector
/// de tonalidad que transporta en vivo (sin guardar nada hasta que se
/// confirme — ver `_semitonos`).
///
/// Encabezado y mapa de partes (chips de sección) quedan fijos arriba al
/// hacer scroll — ver `_MapaPartesDelegate` — y la barra inferior reúne
/// los tres controles de lectura: tamaño de letra, ocultar acordes y
/// auto-scroll.
class DetalleAlabanzaScreen extends StatefulWidget {
  const DetalleAlabanzaScreen({super.key, required this.cancionId, this.semitonosIniciales = 0});
  final int semitonosIniciales;

  final String cancionId;

  @override
  State<DetalleAlabanzaScreen> createState() => _DetalleAlabanzaScreenState();
}

class _DetalleAlabanzaScreenState extends State<DetalleAlabanzaScreen> {
  late int _semitonos = widget.semitonosIniciales;
  bool _soloLetra = false;
  bool _autoScroll = false;
  int _indiceActivo = 0;

  final _scrollController = ScrollController();
  final _claves = <int, GlobalKey>{};
  Timer? _autoScrollTimer;

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _moverSemitono(int delta) {
    setState(() => _semitonos = (_semitonos + delta) % 12);
  }

  void _alternarSoloLetra() => setState(() => _soloLetra = !_soloLetra);

  GlobalKey _claveParaIndice(int indice) => _claves.putIfAbsent(indice, () => GlobalKey());

  void _irASeccion(int indice) {
    setState(() => _indiceActivo = indice);
    final contexto = _claves[indice]?.currentContext;
    if (contexto != null) {
      Scrollable.ensureVisible(
        contexto,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _alternarAutoScroll() {
    final activar = !_autoScroll;
    setState(() => _autoScroll = activar);
    if (activar) {
      _iniciarAutoScroll();
    } else {
      _autoScrollTimer?.cancel();
      _autoScrollTimer = null;
    }
  }

  void _detenerAutoScrollPorToque() {
    if (!_autoScroll) return;
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
    setState(() => _autoScroll = false);
  }

  void _iniciarAutoScroll() {
    _autoScrollTimer?.cancel();
    // TODO: dejar que el usuario elija la velocidad; por ahora es fija.
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
      if (!_scrollController.hasClients) return;
      final posicion = _scrollController.position;
      final destino = (posicion.pixels + 1.2).clamp(0.0, posicion.maxScrollExtent);
      _scrollController.jumpTo(destino);
      if (destino >= posicion.maxScrollExtent) _alternarAutoScroll();
    });
  }

  Future<void> _mostrarControlTamano() async {
    final preferencias = context.read<PreferenciasService>();
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateHoja) {
          final tema = Theme.of(context);
          final escala = preferencias.escalaTextoCancion;

          Future<void> cambiar(double delta) async {
            final nuevo = double.parse(
              (escala + delta).clamp(0.85, 1.6).toStringAsFixed(1),
            );
            await preferencias.cambiarEscalaTextoCancion(nuevo);
            setStateHoja(() {});
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Tamaño de letra y acorde', style: tema.textTheme.titleMedium),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      tooltip: 'Achicar letra',
                      iconSize: 32,
                      onPressed: escala <= 0.85 ? null : () => cambiar(-0.1),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        '${(escala * 100).round()}%',
                        textAlign: TextAlign.center,
                        style: tema.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      tooltip: 'Agrandar letra',
                      iconSize: 32,
                      onPressed: escala >= 1.6 ? null : () => cambiar(0.1),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final escala = context.watch<PreferenciasService>().escalaTextoCancion;
    return Scaffold(
      body: Listener(
        onPointerDown: (_) => _detenerAutoScrollPorToque(),
        child: StreamBuilder<Cancion?>(
          stream: context
              .read<Repositorio<Cancion>>()
              .watchAll()
              .map((lista) => lista.where((c) => c.id == widget.cancionId).firstOrNull),
          builder: (context, snapshot) {
            final cancion = snapshot.data;
            if (cancion == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return StreamBuilder<List<Ritmo>>(
              stream: context.read<Repositorio<Ritmo>>().watchAll(),
              builder: (context, snapshotRitmos) {
                final nombreRitmo = cancion.ritmoId == null
                    ? null
                    : (snapshotRitmos.data ?? const <Ritmo>[])
                        .where((r) => r.id == cancion.ritmoId)
                        .firstOrNull
                        ?.nombre;
                return StreamBuilder<List<Artista>>(
                  stream: context.read<Repositorio<Artista>>().watchAll(),
                  builder: (context, snapshotArtistas) {
                    final nombreArtista = cancion.artistaId == null
                        ? null
                        : (snapshotArtistas.data ?? const <Artista>[])
                            .where((a) => a.id == cancion.artistaId)
                            .firstOrNull
                            ?.nombre;
                    return StreamBuilder<List<Nota>>(
                      stream: context.read<NotaRepository>().watchAll(),
                      builder: (context, snapshotNotas) {
                        final notas = (snapshotNotas.data ?? const <Nota>[])
                            .where((n) => n.cancionId == cancion.id)
                            .toList();
                        return _Contenido(
                          cancion: cancion,
                          nombreArtista: nombreArtista,
                          nombreRitmo: nombreRitmo,
                          notas: notas,
                          semitonos: _semitonos,
                          onBajarTono: () => _moverSemitono(-1),
                          onSubirTono: () => _moverSemitono(1),
                          soloLetra: _soloLetra,
                          escala: escala,
                          scrollController: _scrollController,
                          indiceActivo: _indiceActivo,
                          claveParaIndice: _claveParaIndice,
                          onTapChip: _irASeccion,
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
      bottomNavigationBar: _BarraInferior(
        soloLetra: _soloLetra,
        autoScroll: _autoScroll,
        onAlternarSoloLetra: _alternarSoloLetra,
        onAlternarAutoScroll: _alternarAutoScroll,
        onAjustarTamano: _mostrarControlTamano,
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Estrella para marcar/desmarcar esta Cancion como favorita — mismo
/// recorte "Favoritas" que `RepertorioScreen`, ver `FavoritaRepository`.
class _AccionFavorita extends StatelessWidget {
  const _AccionFavorita({required this.cancionId});

  final String cancionId;

  @override
  Widget build(BuildContext context) {
    final repositorio = context.read<FavoritaRepository>();
    return StreamBuilder<Set<String>>(
      stream: repositorio.watchIds(),
      builder: (context, snapshot) {
        final esFavorita = snapshot.data?.contains(cancionId) ?? false;
        return IconButton(
          icon: Icon(
            esFavorita ? Icons.star_rounded : Icons.star_border_rounded,
            color: esFavorita ? AppTheme.colorAcorde(Theme.of(context).brightness) : null,
          ),
          tooltip: esFavorita ? 'Quitar de favoritas' : 'Marcar favorita',
          onPressed: () =>
              esFavorita ? repositorio.desmarcar(cancionId) : repositorio.marcar(cancionId),
        );
      },
    );
  }
}

/// Texto "sin transportar" / "+2 semitonos" del bloque de tono — `_semitonos`
/// vive en `[0, 11]` (así lo da el operador `%` de Dart), así que lo que
/// pasa de 6 se vuelve a leer como un descenso corto en vez de un ascenso
/// largo (ej. 11 se lee "-1 semitono", no "+11").
String _textoTransporte(int semitonos) {
  if (semitonos == 0) return 'sin transportar';
  final firmado = semitonos > 6 ? semitonos - 12 : semitonos;
  final signo = firmado > 0 ? '+' : '-';
  return '$signo${firmado.abs()} semitonos';
}

class _BloqueTono extends StatelessWidget {
  final bool medley;
  const _BloqueTono({
    required this.medley,
    required this.tonoOriginal,
    required this.tonoActual,
    required this.semitonos,
    required this.onBajarTono,
    required this.onSubirTono,
  });

  final String tonoOriginal;
  final String tonoActual;
  final int semitonos;
  final VoidCallback onBajarTono;
  final VoidCallback onSubirTono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: esOscuro ? tema.colorScheme.surfaceContainerLow : tema.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              esOscuro ? tema.colorScheme.surfaceContainerHighest : tema.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (medley)
            Expanded(child: Text('Tono del medley', style: tema.textTheme.labelLarge))
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Tono',
                  style: TextStyle(fontSize: 12, color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                Text(
                  'Original $tonoOriginal · ${_textoTransporte(semitonos)}',
                  style:
                      tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          SelectorTonalidad(
            tono: medley
                ? (semitonos == 0
                    ? '±0'
                    : semitonos > 6
                        ? '${semitonos - 12}'
                        : '+$semitonos')
                : tonoActual,
            onBajar: onBajarTono,
            onSubir: onSubirTono,
            tamanoBoton: 44,
            estiloTono: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.colorAcorde(tema.brightness),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un chip ya resuelto del mapa de partes: su índice (para buscar el
/// `GlobalKey` de la sección a la que apunta) y el texto a mostrar, ya con
/// el "×N" de las repeticiones incluido si corresponde.
class _ChipInfo {
  const _ChipInfo({required this.indice, required this.texto, this.esParte = false});
  final bool esParte;

  final int indice;
  final String texto;
}

/// Arma, a partir de los bloques puros de `armarBloques`, los widgets del
/// cuerpo (tarjetas de sección y filas de repetición) y los chips del mapa
/// de partes — un chip por sección visible, con su conteo de repeticiones
/// ya plegado adentro ("Verso ×2") en vez de un chip por cada copia.
({List<Widget> widgets, List<_ChipInfo> chips}) _armarContenidoBloques({
  required List<BloqueVista> bloques,
  required String tonoActual,
  required bool soloLetra,
  required double escala,
  required String cancionId,
  required String cancionTitulo,
  required List<Nota> notas,
  required Set<String> etiquetasConNota,
  required GlobalKey Function(int) claveParaIndice,
}) {
  // En modo "Solo letra" las secciones de puro acorde (Intro, interludio)
  // no aportan nada para leer — se ocultan junto con sus repeticiones.
  final ocultasPorSoloLetra = <SeccionChordPro>{};
  if (soloLetra) {
    for (final bloque in bloques) {
      if (bloque is BloqueSeccion && bloque.soloAcordes) {
        ocultasPorSoloLetra.add(bloque.seccion);
      }
    }
  }

  // Si vuelve la misma canción tras otra parte, se inicia un conteo nuevo.
  final primera = <SeccionChordPro, BloqueSeccion>{};
  final totales = <BloqueSeccion, int>{};
  for (final bloque in bloques) {
    switch (bloque) {
      case BloqueSeccion(:final seccion):
        primera[seccion] = bloque;
        totales[bloque] = 1;
        break;
      case BloqueRepeticion(:final seccion, :final consecutivas):
        final destino = primera[seccion]!;
        totales[destino] = totales[destino]! + (consecutivas == null ? 1 : consecutivas - 1);
        break;
      case BloqueSeccionVacia():
        break;
    }
  }

  List<Nota> notasDe(String etiqueta) => notas.where((n) => n.seccionEtiqueta == etiqueta).toList();

  var contador = 0;
  final chips = <_ChipInfo>[];
  final widgets = <Widget>[];
  String? parte;
  var numero = 0;
  void iniciarParte(SeccionChordPro s) {
    final titulo = s.parte;
    if (titulo == parte) return;
    parte = titulo;
    if (titulo == null) return;
    final indice = contador++;
    chips.add(_ChipInfo(indice: indice, texto: titulo, esParte: true));
    widgets.add(_TituloParte(
        key: claveParaIndice(indice),
        numero: ++numero,
        titulo: titulo,
        tono: s.tonoBase == tonoActual ? null : s.tonoBase));
  }

  for (final bloque in bloques) {
    switch (bloque) {
      case BloqueSeccion(:final seccion, :final soloAcordes):
        if (ocultasPorSoloLetra.contains(seccion)) break;
        iniciarParte(seccion);
        final indice = contador++;
        final total = totales[bloque] ?? 1;
        chips.add(_ChipInfo(
          indice: indice,
          texto: total > 1 ? '${seccion.etiqueta} ×$total' : seccion.etiqueta,
        ));
        widgets.add(KeyedSubtree(
          key: claveParaIndice(indice),
          child: _SeccionWidget(
            seccion: seccion,
            soloAcordes: soloAcordes,
            cancionId: cancionId,
            cancionTitulo: cancionTitulo,
            mostrarAcordes: !soloLetra,
            escala: escala,
            notas: notasDe(seccion.etiqueta),
          ),
        ));
        break;
      case BloqueSeccionVacia(:final seccion):
        if (!etiquetasConNota.contains(seccion.etiqueta)) break;
        iniciarParte(seccion);
        final indice = contador++;
        chips.add(_ChipInfo(indice: indice, texto: seccion.etiqueta));
        widgets.add(KeyedSubtree(
          key: claveParaIndice(indice),
          child: _SeccionWidget(
            seccion: seccion,
            soloAcordes: false,
            cancionId: cancionId,
            cancionTitulo: cancionTitulo,
            mostrarAcordes: !soloLetra,
            escala: escala,
            notas: notasDe(seccion.etiqueta),
          ),
        ));
        break;
      case BloqueRepeticion(:final seccion, :final consecutivas):
        if (ocultasPorSoloLetra.contains(seccion)) break;
        widgets.add(_FilaRepeticion(seccion: seccion, consecutivas: consecutivas));
        break;
    }
  }

  return (widgets: widgets, chips: chips);
}

class _Contenido extends StatelessWidget {
  const _Contenido({
    required this.cancion,
    required this.nombreArtista,
    required this.nombreRitmo,
    required this.notas,
    required this.semitonos,
    required this.onBajarTono,
    required this.onSubirTono,
    required this.soloLetra,
    required this.escala,
    required this.scrollController,
    required this.indiceActivo,
    required this.claveParaIndice,
    required this.onTapChip,
  });

  final Cancion cancion;
  final String? nombreArtista;
  final String? nombreRitmo;
  final List<Nota> notas;
  final int semitonos;
  final VoidCallback onBajarTono;
  final VoidCallback onSubirTono;
  final bool soloLetra;
  final double escala;
  final ScrollController scrollController;
  final int indiceActivo;
  final GlobalKey Function(int) claveParaIndice;
  final ValueChanged<int> onTapChip;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final origenIndice = _escalaCromatica.indexOf(cancion.tonoOriginal);
    final tonoActual = origenIndice == -1
        ? cancion.tonoOriginal
        : _escalaCromatica[(origenIndice + semitonos) % 12];

    final cancionChordPro = ChordProParser.parse(cancion.contenidoChordPro).transponer(semitonos);
    final etiquetasConNota = notas.map((n) => n.seccionEtiqueta).whereType<String>().toSet();

    final partes = cancionChordPro.esMedley
        ? armarPartesMedley(cancionChordPro,
            tonoActual: Acorde.parse(cancion.tonoOriginal).transponer(semitonos).toString(),
            soloLetra: soloLetra,
            conNota: etiquetasConNota)
        : <ParteMedleyVista>[];
    final total = partes.where((p) => p.numero > 0).length;
    final subtitulo = [
      if (cancionChordPro.esMedley) 'Medley · $total ${total == 1 ? "canción" : "canciones"}',
      if (nombreArtista != null && nombreArtista!.isNotEmpty) nombreArtista!,
      if (nombreRitmo != null && nombreRitmo!.isNotEmpty) nombreRitmo!,
      if (cancion.bpm != null) '${cancion.bpm} BPM',
      if (cancion.compas != null) cancion.compas!,
    ].join(' · ');

    final inicio = <Widget>[
      SliverAppBar(
        pinned: true,
        toolbarHeight: 64,
        titleSpacing: 0,
        // Flecha de volver explícita: con `titleSpacing: 0` y un título de
        // dos líneas no hay que depender de que el AppBar la infiera.
        leading: BackButton(
          color: tema.colorScheme.onSurface,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cancion.titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Inter (el `textTheme`), no el Poppins azul de
              // `appBarTheme`: acá el título es el nombre de la canción,
              // no un encabezado de pantalla, y tiene que leerse sobrio.
              style: tema.textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: tema.colorScheme.onSurface,
              ),
            ),
            if (subtitulo.isNotEmpty)
              Text(
                subtitulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // Estilo completo desde el `textTheme` (no un `TextStyle`
                // suelto): si no, hereda el Poppins negrita que el AppBar
                // le pone a su título por `DefaultTextStyle`.
                style: tema.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actionsIconTheme: IconThemeData(color: tema.colorScheme.onSurfaceVariant),
        actions: [
          _AccionFavorita(cancionId: cancion.id),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Editar alabanza',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AgregarAlabanzaScreen(cancionExistente: cancion),
              ),
            ),
          ),
        ],
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: _BloqueTono(
            medley: cancionChordPro.esMedley,
            tonoOriginal: cancion.tonoOriginal,
            tonoActual: tonoActual,
            semitonos: semitonos,
            onBajarTono: onBajarTono,
            onSubirTono: onSubirTono,
          ),
        ),
      ),
    ];
    if (partes.isNotEmpty) {
      return _VistaMedley(partes: partes, inicio: inicio, datos: this);
    }
    final bloques = armarBloques(cancionChordPro);
    final resultado = _armarContenidoBloques(
      bloques: bloques,
      tonoActual: tonoActual,
      soloLetra: soloLetra,
      escala: escala,
      cancionId: cancion.id,
      cancionTitulo: cancion.titulo,
      notas: notas,
      etiquetasConNota: etiquetasConNota,
      claveParaIndice: claveParaIndice,
    );
    return CustomScrollView(
      controller: scrollController,
      slivers: [
        ...inicio,
        SliverPersistentHeader(
          pinned: true,
          delegate: _MapaPartesDelegate(
            chips: resultado.chips,
            indiceActivo: indiceActivo,
            onTap: onTapChip,
            colorFondo: tema.scaffoldBackgroundColor,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          sliver: SliverList.list(children: resultado.widgets),
        ),
      ],
    );
  }
}

/// Mapa de partes: una fila horizontal de chips, uno por sección visible,
/// fija bajo el AppBar al hacer scroll (por eso vive en un
/// `SliverPersistentHeader` con `pinned: true` en vez de un `SliverToBoxAdapter`
/// común).
class _MapaPartesDelegate extends SliverPersistentHeaderDelegate {
  const _MapaPartesDelegate({
    required this.chips,
    required this.indiceActivo,
    required this.onTap,
    required this.colorFondo,
  });

  final List<_ChipInfo> chips;
  final int indiceActivo;
  final ValueChanged<int> onTap;
  final Color colorFondo;

  @override
  double get minExtent => 48;

  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: colorFondo,
      alignment: Alignment.centerLeft,
      child: ScrollConfiguration(
        behavior: const ScrollBehavior().copyWith(scrollbars: false),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: chips.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final chip = chips[i];
            if (chip.esParte) {
              final c = Theme.of(context).colorScheme;
              return Tooltip(
                  message: chip.texto,
                  child: InkWell(
                      onTap: () => onTap(chip.indice),
                      child: Container(
                          constraints: const BoxConstraints(maxWidth: 110),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.only(left: 8),
                          decoration:
                              BoxDecoration(border: Border(left: BorderSide(color: c.outline))),
                          child: Text(chip.texto,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.onSurfaceVariant)))));
            }
            return _ChipSeccion(
              texto: chip.texto,
              activo: chip.indice == indiceActivo,
              onTap: () => onTap(chip.indice),
            );
          },
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _MapaPartesDelegate oldDelegate) {
    return oldDelegate.indiceActivo != indiceActivo ||
        oldDelegate.colorFondo != colorFondo ||
        oldDelegate.chips.length != chips.length ||
        !_mismosChips(oldDelegate.chips, chips);
  }

  static bool _mismosChips(List<_ChipInfo> a, List<_ChipInfo> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].texto != b[i].texto || a[i].esParte != b[i].esParte) return false;
    }
    return true;
  }
}

class _TituloParte extends StatelessWidget {
  const _TituloParte({super.key, required this.titulo, required this.numero, required this.tono});
  final String titulo;
  final int numero;
  final String? tono;
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final azul = AppTheme.colorAcorde(tema.brightness);
    return Padding(
        padding: EdgeInsets.only(top: numero == 1 ? 8 : 24, bottom: 8),
        child: Column(children: [
          Row(children: [
            CircleAvatar(
                radius: 14,
                backgroundColor: AppTheme.colorFichaAcorde(tema.brightness),
                child: Text('$numero',
                    style: TextStyle(fontWeight: FontWeight.w800, color: azul, fontSize: 14))),
            const SizedBox(width: 10),
            Expanded(
                child: Semantics(
                    header: true,
                    child: Text(titulo,
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: tema.colorScheme.onSurface)))),
            if (tono != null)
              Text('Tono $tono', style: TextStyle(color: azul, fontWeight: FontWeight.w700))
          ]),
          Divider(thickness: 1, color: tema.colorScheme.outlineVariant)
        ]));
  }
}

class _ChipSeccion extends StatelessWidget {
  const _ChipSeccion({required this.texto, required this.activo, required this.onTap});

  final String texto;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: activo ? tema.colorScheme.primary : tema.colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            texto,
            style: tema.textTheme.labelMedium?.copyWith(
              color: activo ? Colors.white : tema.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _SeccionWidget extends StatelessWidget {
  const _SeccionWidget({
    required this.seccion,
    required this.soloAcordes,
    required this.cancionId,
    required this.cancionTitulo,
    required this.mostrarAcordes,
    required this.escala,
    required this.notas,
    this.integrada = false,
  });

  final SeccionChordPro seccion;
  final bool soloAcordes;
  final String cancionId;
  final String cancionTitulo;
  final bool mostrarAcordes;
  final double escala;
  final List<Nota> notas;
  final bool integrada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esOscuro = tema.brightness == Brightness.dark;
    return Container(
      margin: integrada ? null : const EdgeInsets.only(bottom: 12),
      padding: integrada ? const EdgeInsets.only(bottom: 8) : const EdgeInsets.all(14),
      decoration: integrada
          ? null
          : BoxDecoration(
              color: esOscuro ? tema.colorScheme.surfaceContainer : tema.colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tema.colorScheme.outlineVariant),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    if (integrada)
                      Container(
                        constraints: const BoxConstraints(minHeight: 22),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                            color: tema.colorScheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6)),
                        child: Text(seccion.etiqueta.toUpperCase(),
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: tema.colorScheme.onSurfaceVariant)),
                      )
                    else
                      Text(
                        seccion.etiqueta.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ).copyWith(color: tema.colorScheme.onSurfaceVariant),
                      ),
                    // Solo aparece si esta parte puntual cambia de tono
                    // respecto al resto de la canción — popurrís/medleys.
                    // Ver doc de `SeccionChordPro.tonoBase`.
                    if (!integrada && seccion.tonoBase != null)
                      Text(
                        'Tono ${seccion.tonoBase}',
                        style: tema.textTheme.labelMedium
                            ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.note_add_outlined, size: integrada ? 17 : 20),
                tooltip: 'Agregar nota en esta sección',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AgregarNotaScreen(
                      cancionId: cancionId,
                      cancionTitulo: cancionTitulo,
                      seccionEtiqueta: seccion.etiqueta,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (soloAcordes)
            _FichasAcorde(seccion: seccion, escala: escala)
          else
            for (final linea in seccion.lineas)
              LineaChordProWidget(
                linea: linea,
                mostrarAcordes: mostrarAcordes,
                escala: escala,
              ),
          if (notas.isNotEmpty) _NotasEnTarjeta(notas: notas),
        ],
      ),
    );
  }
}

/// Fichas de acorde para una sección de solo acordes (Intro, interludio):
/// en vez de `LineaChordProWidget` (pensado para letra+acorde), una fila
/// de acordes sueltos, más fácil de leer de un vistazo.
class _FichasAcorde extends StatelessWidget {
  const _FichasAcorde({required this.seccion, required this.escala});

  final SeccionChordPro seccion;
  final double escala;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final acordes = seccion.lineas.expand((l) => l.elementos);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final elemento in acordes)
          if (!elemento.acorde)
            Text(elemento.texto,
                style: TextStyle(color: tema.colorScheme.onSurfaceVariant, fontSize: 16 * escala))
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.colorFichaAcorde(tema.brightness),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                elemento.texto,
                style: TextStyle(
                  fontSize: 16 * escala,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.colorAcorde(tema.brightness),
                ),
              ),
            ),
      ],
    );
  }
}

class _NotasEnTarjeta extends StatelessWidget {
  const _NotasEnTarjeta({required this.notas});

  final List<Nota> notas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final nota in notas)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                nota.texto,
                style: TextStyle(
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fila compacta para una sección que repite exactamente una ya mostrada
/// antes — ver `BloqueRepeticion`. Borde punteado dibujado a mano
/// (`_BordePunteadoPainter`) para no agregar una dependencia nueva solo
/// por esto.
class _FilaRepeticion extends StatelessWidget {
  const _FilaRepeticion(
      {required this.seccion, required this.consecutivas, this.integrada = false});
  final bool integrada;

  final SeccionChordPro seccion;
  final int? consecutivas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final texto = consecutivas != null ? 'repetir $consecutivas veces' : 'repetir';
    if (integrada) {
      return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text('↻ ${seccion.etiqueta} · $texto', style: tema.textTheme.bodySmall));
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CustomPaint(
        painter: _BordePunteadoPainter(color: tema.colorScheme.outlineVariant),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.repeat, size: 18, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(
                seccion.etiqueta,
                style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 6),
              Text(
                texto,
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BordePunteadoPainter extends CustomPainter {
  const _BordePunteadoPainter({required this.color});

  final Color color;
  static const _radio = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    final trazado = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(_radio)));
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const anchoGuion = 4.0;
    const espacio = 3.0;
    for (final medida in trazado.computeMetrics()) {
      var distancia = 0.0;
      while (distancia < medida.length) {
        final hasta = (distancia + anchoGuion).clamp(0.0, medida.length);
        canvas.drawPath(medida.extractPath(distancia, hasta), pincel);
        distancia += anchoGuion + espacio;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BordePunteadoPainter oldDelegate) => oldDelegate.color != color;
}

/// Barra inferior fija con los tres controles de lectura — ver
/// `_BotonBarraInferior`. "Auto-scroll" es el botón primario del grupo: se
/// ve relleno del acento aunque esté apagado, para que se note que es la
/// acción principal de la barra.
class _BarraInferior extends StatelessWidget {
  const _BarraInferior({
    required this.soloLetra,
    required this.autoScroll,
    required this.onAlternarSoloLetra,
    required this.onAlternarAutoScroll,
    required this.onAjustarTamano,
  });

  final bool soloLetra;
  final bool autoScroll;
  final VoidCallback onAlternarSoloLetra;
  final VoidCallback onAlternarAutoScroll;
  final VoidCallback onAjustarTamano;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      decoration: BoxDecoration(
        color: tema.colorScheme.surface,
        border: Border(top: BorderSide(color: tema.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: _BotonBarraInferior(
                texto: 'A− A+',
                tooltip: 'Tamaño de letra y acorde',
                activo: false,
                onTap: onAjustarTamano,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BotonBarraInferior(
                texto: 'Solo letra',
                tooltip: soloLetra ? 'Mostrar acordes' : 'Ocultar acordes',
                activo: soloLetra,
                onTap: onAlternarSoloLetra,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BotonBarraInferior(
                texto: 'Auto-scroll',
                tooltip: autoScroll ? 'Detener auto-scroll' : 'Iniciar auto-scroll',
                activo: autoScroll,
                primario: true,
                onTap: onAlternarAutoScroll,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonBarraInferior extends StatelessWidget {
  const _BotonBarraInferior({
    required this.texto,
    required this.tooltip,
    required this.activo,
    required this.onTap,
    this.primario = false,
  });

  final String texto;
  final String tooltip;
  final bool activo;
  final bool primario;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final relleno = primario || activo;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: relleno
            ? tema.colorScheme.primary
            : tema.brightness == Brightness.dark
                ? tema.colorScheme.surfaceContainerHighest
                : tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 44,
            alignment: Alignment.center,
            child: Text(
              texto,
              style: tema.textTheme.labelLarge?.copyWith(
                color: relleno ? Colors.white : tema.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Comparte las fichas, repeticiones y líneas de la vista de lectura sin acciones de notas.
Widget vistaPreviaAlabanza(CancionChordPro cancion, {int? limite}) {
  final partes = CancionChordPro(
    secciones: cancion.secciones.take(limite ?? cancion.secciones.length).toList(),
  );
  final bloques = armarBloques(partes);
  String? anterior;
  var numero = 0;
  final titulos = <BloqueVista, Widget>{};
  for (final bloque in bloques.whereType<BloqueSeccion>()) {
    final titulo = bloque.seccion.parte;
    if (titulo == anterior) continue;
    anterior = titulo;
    if (titulo != null) {
      titulos[bloque] = _TituloParte(titulo: titulo, numero: ++numero, tono: null);
    }
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final bloque in bloques)
        switch (bloque) {
          BloqueRepeticion(:final seccion, :final consecutivas) =>
            _FilaRepeticion(seccion: seccion, consecutivas: consecutivas),
          BloqueSeccionVacia() => const SizedBox.shrink(),
          BloqueSeccion(:final seccion, :final soloAcordes) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (titulos[bloque] != null) titulos[bloque]!,
                  Text(
                    [
                      seccion.etiqueta,
                      if (seccion.tonoBase != null) 'Tono ${seccion.tonoBase}',
                    ].join(' · '),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (soloAcordes)
                    _FichasAcorde(seccion: seccion, escala: 1)
                  else
                    for (final linea in seccion.lineas)
                      LineaChordProWidget(
                        linea: linea,
                        mostrarAcordes: true,
                        escala: 1,
                      ),
                ],
              ),
            ),
        },
    ],
  );
}
