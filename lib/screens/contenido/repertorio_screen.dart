import 'package:app_alabanzas/widgets/toast_unisono.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/genero_colores.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/repositories/favorita_repository.dart';
import 'package:app_alabanzas/screens/contenido/agregar_alabanza_screen.dart';
import 'package:app_alabanzas/screens/contenido/detalle_alabanza_screen.dart';
import 'package:app_alabanzas/widgets/dialogo_nuevo_genero.dart';
import 'package:app_alabanzas/widgets/espera_con_aviso.dart';
import '../../services/preferencias_service.dart';
import 'controles_alabanza.dart';

class RepertorioScreen extends StatefulWidget {
  const RepertorioScreen({super.key});

  @override
  State<RepertorioScreen> createState() => _RepertorioScreenState();
}

class _RepertorioScreenState extends State<RepertorioScreen> {
  final _busquedaController = TextEditingController();
  String _busqueda = '';
  String? _generoFiltro;
  // "Sin género" también filtra (a canciones con ritmoId nulo) pero no
  // tiene un id de Ritmo real — no puede representarse con
  // `_generoFiltro`, así que es un flag aparte.
  bool _soloSinGenero = false;
  // "Favoritas" es un recorte personal, no un género — mismo motivo que
  // `_soloSinGenero` para ser un flag propio en vez de forzarlo dentro
  // de `_generoFiltro`.
  bool _soloFavoritas = false;
  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  void _filtrar({String? genero, bool sin = false, bool favoritas = false}) =>
      setState(() {
        _generoFiltro = genero;
        _soloSinGenero = sin;
        _soloFavoritas = favoritas;
      });
  Future<void> _agregarGenero(BuildContext context, List<Ritmo> generos) async {
    final repositorio = context.read<Repositorio<Ritmo>>();
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => const DialogoNuevoGenero(),
    );
    if (nombre == null || nombre.isEmpty) return;
    // Sin distinguir mayúsculas, para no terminar con "Adoración" y
    // "adoración" como dos géneros separados — mismo criterio que al
    // agregar un género desde Nueva alabanza.
    for (final ritmo in generos) {
      if (ritmo.nombre.toLowerCase() == nombre.toLowerCase()) {
        if (context.mounted) {
          mostrarToast(context, 'Ya existía el género "${ritmo.nombre}"');
        }
        return;
      }
    }
    await repositorio.crear(Ritmo(id: '', nombre: nombre));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = tema.colorScheme;
    final preferencias = context.watch<PreferenciasService>();
    final orden = preferencias.ordenRepertorio;
    void abrir([bool importar = false]) => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => AgregarAlabanzaScreen(
                modoInicial: importar ? ModoAlta.lacuerda : ModoAlta.cero)));
    return Scaffold(
      appBar: AppBar(
          title: Text('Repertorio',
              style: tema.textTheme.titleLarge?.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: c.onSurface)),
          actions: [
            Padding(
                padding: const EdgeInsets.only(right: 16),
                child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(44, 40),
                        shape: const StadiumBorder()),
                    onPressed: () => abrir(),
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar')))
          ]),
      body: StreamBuilder<Set<String>>(
        stream: context.read<FavoritaRepository>().watchIds(),
        builder: (context, snapshotFavoritos) {
          final favoritoIds = snapshotFavoritos.data ?? const <String>{};
          void alternarFavorita(Cancion cancion) {
            final repositorio = context.read<FavoritaRepository>();
            if (favoritoIds.contains(cancion.id)) {
              repositorio.desmarcar(cancion.id);
            } else {
              repositorio.marcar(cancion.id);
            }
          }

          return StreamBuilder<List<Ritmo>>(
            stream: context.read<Repositorio<Ritmo>>().watchAll(),
            builder: (context, snapshotGeneros) {
              final generos = [...snapshotGeneros.data ?? const <Ritmo>[]]
                ..sort((a, b) => a.nombre.compareTo(b.nombre));
              final generosPorId = {for (final g in generos) g.id: g.nombre};

              // Antes de filtrar/buscar, no solo para agrupar — la
              // búsqueda tiene que poder coincidir con el nombre del
              // artista, así que `nombreArtista` hace falta más arriba
              // que la lista ya filtrada de Cancion (ver más abajo).
              return StreamBuilder<List<Artista>>(
                stream: context.read<Repositorio<Artista>>().watchAll(),
                builder: (context, snapshotArtistas) {
                  final artistasPorId = {
                    for (final a in snapshotArtistas.data ?? const <Artista>[])
                      a.id: a.nombre,
                  };
                  String nombreArtista(Cancion c) => c.artistaId == null
                      ? ''
                      : (artistasPorId[c.artistaId] ?? '');

                  return Column(
                    children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                          child: TextField(
                              controller: _busquedaController,
                              onChanged: (valor) =>
                                  setState(() => _busqueda = valor.trim()),
                              decoration: InputDecoration(
                                  hintText: 'Buscar título, artista o etiqueta',
                                  hintStyle: const TextStyle(fontSize: 14),
                                  prefixIcon: const Icon(Icons.search),
                                  filled: true,
                                  fillColor: c.surfaceContainer,
                                  constraints:
                                      const BoxConstraints.tightFor(height: 48),
                                  border: OutlineInputBorder(
                                      borderSide: BorderSide.none,
                                      borderRadius:
                                          BorderRadius.circular(12))))),
                      Expanded(
                        child: StreamBuilder<List<Cancion>>(
                          stream:
                              context.read<Repositorio<Cancion>>().watchAll(),
                          builder: (context, snapshotCanciones) {
                            if (!snapshotCanciones.hasData) {
                              return const EsperaConAviso();
                            }
                            final todas = snapshotCanciones.data!;
                            var canciones = [...todas];
                            if (_busqueda.isNotEmpty) {
                              // Sin distinguir mayúsculas; el término ya
                              // llega sin espacios al borde (ver
                              // `onChanged`, arriba). Título, artista o
                              // cualquier etiqueta alcanzan para
                              // coincidir — no hace falta acordarse del
                              // título exacto.
                              final termino = _busqueda.toLowerCase();
                              canciones = canciones.where((c) {
                                if (c.titulo.toLowerCase().contains(termino)) {
                                  return true;
                                }
                                if (nombreArtista(c)
                                    .toLowerCase()
                                    .contains(termino)) {
                                  return true;
                                }
                                return c.etiquetas.any(
                                    (e) => e.toLowerCase().contains(termino));
                              }).toList();
                            }
                            if (_soloFavoritas) {
                              canciones = canciones
                                  .where((c) => favoritoIds.contains(c.id))
                                  .toList();
                            } else if (_soloSinGenero) {
                              canciones = canciones
                                  .where((c) => c.ritmoId == null)
                                  .toList();
                            } else if (_generoFiltro != null) {
                              canciones = canciones
                                  .where((c) => c.ritmoId == _generoFiltro)
                                  .toList();
                            }
                            final todasActivas = !_soloFavoritas &&
                                !_soloSinGenero &&
                                _generoFiltro == null;
                            final filtro = _soloFavoritas
                                ? 'Favoritas'
                                : _soloSinGenero
                                    ? 'Sin género'
                                    : generosPorId[_generoFiltro] ?? 'Todas';
                            canciones.sort((a, b) {
                              final cmp = switch (orden) {
                                0 => (b.creadaEn?.millisecondsSinceEpoch ?? 0)
                                    .compareTo(
                                        a.creadaEn?.millisecondsSinceEpoch ??
                                            0),
                                2 => nombreArtista(a)
                                    .toLowerCase()
                                    .compareTo(nombreArtista(b).toLowerCase()),
                                _ => 0
                              };
                              return cmp != 0
                                  ? cmp
                                  : a.titulo
                                      .toLowerCase()
                                      .compareTo(b.titulo.toLowerCase());
                            });
                            return Column(children: [
                              SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: Row(children: [
                                    ficha('Todas · ${todas.length}',
                                        todasActivas, () => _filtrar()),
                                    ficha('Favoritas', _soloFavoritas,
                                        () => _filtrar(favoritas: true)),
                                    for (final g in generos)
                                      ficha(g.nombre, _generoFiltro == g.id,
                                          () => _filtrar(genero: g.id),
                                          punto: colorDeGenero(generos, g.id)),
                                    if (_soloSinGenero ||
                                        todas.any((a) => a.ritmoId == null))
                                      ficha('Sin género', _soloSinGenero,
                                          () => _filtrar(sin: true)),
                                    ficha('+ Género', false,
                                        () => _agregarGenero(context, generos))
                                  ])),
                              Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: Row(children: [
                                    Expanded(
                                        child: Text(canciones.length == 1
                                            ? '1 alabanza'
                                            : '${canciones.length} alabanzas')),
                                    TextButton(
                                        onPressed: () =>
                                            preferencias.cambiarOrdenRepertorio(
                                                (orden + 1) % 3),
                                        child: Text('Orden: ${[
                                          'recientes',
                                          'A–Z',
                                          'por artista'
                                        ][orden]}'))
                                  ])),
                              Expanded(
                                  child: ListView.builder(
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 0, 16, 24),
                                      itemCount: canciones.length + 1,
                                      itemBuilder: (context, i) {
                                        if (i == canciones.length) {
                                          if (todas.isEmpty) {
                                            return Column(children: [
                                              const Text(
                                                  'Todavía no hay alabanzas'),
                                              FilledButton(
                                                  onPressed: () => abrir(),
                                                  child: const Text(
                                                      'Agregar alabanza')),
                                              TextButton(
                                                  onPressed: () => abrir(true),
                                                  child: const Text(
                                                      'Importar de LaCuerda'))
                                            ]);
                                          }
                                          return Column(children: [
                                            if (canciones.isEmpty)
                                              Text(
                                                  'No hay alabanzas en $filtro'),
                                            const SizedBox(height: 20),
                                            Punteado(InkWell(
                                                onTap: () => abrir(true),
                                                child: Padding(
                                                    padding:
                                                        const EdgeInsets.all(
                                                            16),
                                                    child: Row(children: [
                                                      Icon(Icons.link,
                                                          color: c.primary),
                                                      const SizedBox(width: 12),
                                                      const Expanded(
                                                          child: Text.rich(TextSpan(
                                                              text:
                                                                  '¿Tienes el enlace de LaCuerda? ',
                                                              children: [
                                                            TextSpan(
                                                                text:
                                                                    'Importa una alabanza en segundos.',
                                                                style: TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold))
                                                          ])))
                                                    ]))))
                                          ]);
                                        }
                                        final a = canciones[i];
                                        const radio = Radius.circular(14);
                                        return Material(
                                            color: c.surfaceContainerLow,
                                            borderRadius: BorderRadius.vertical(
                                                top: i == 0
                                                    ? radio
                                                    : Radius.zero,
                                                bottom:
                                                    i == canciones.length - 1
                                                        ? radio
                                                        : Radius.zero),
                                            child: Column(children: [
                                              if (i > 0)
                                                const Divider(
                                                    height: 1, thickness: 1),
                                              _TarjetaCancion(
                                                  cancion: a,
                                                  artista: nombreArtista(a),
                                                  genero:
                                                      generosPorId[a.ritmoId],
                                                  esFavorita: favoritoIds
                                                      .contains(a.id),
                                                  onToggleFavorita: () =>
                                                      alternarFavorita(a))
                                            ]));
                                      }))
                            ]);
                          },
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _TarjetaCancion extends StatelessWidget {
  const _TarjetaCancion({
    required this.cancion,
    required this.artista,
    required this.genero,
    required this.esFavorita,
    required this.onToggleFavorita,
  });

  final Cancion cancion;
  final String artista;
  final String? genero;
  final bool esFavorita;
  final VoidCallback onToggleFavorita;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListTile(
      minTileHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      horizontalTitleGap: 10,
      leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: AppTheme.colorFichaAcorde(tema.brightness),
              borderRadius: BorderRadius.circular(10)),
          child: FittedBox(
              child: Text(cancion.tonoOriginal,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.colorAcorde(tema.brightness))))),
      title: Row(children: [
        Flexible(
            child: Text(cancion.titulo,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600))),
        if (esFavorita)
          const Icon(Icons.star_rounded, size: 17, color: AppTheme.acento)
      ]),
      subtitle: Text(
          [
            genero ?? 'Sin género',
            if (artista.isNotEmpty) artista,
            if (cancion.bpm != null) '${cancion.bpm} BPM',
            if (cancion.compas != null) cancion.compas!
          ].join(' · '),
          style: TextStyle(
              fontSize: 13, color: tema.colorScheme.onSurfaceVariant)),
      trailing: const Icon(Icons.chevron_right),
      onLongPress: onToggleFavorita,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DetalleAlabanzaScreen(cancionId: cancion.id),
        ),
      ),
    );
  }
}
