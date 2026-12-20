part of 'detalle_alabanza_screen.dart';

typedef _PosicionMedley = ({int parte, int seccion, double avance});

/// Los destinos quedan montados también cuando están fuera del área visible.
class _VistaMedley extends StatefulWidget {
  const _VistaMedley({required this.partes, required this.inicio, required this.datos});
  final List<ParteMedleyVista> partes;
  final List<Widget> inicio;
  final _Contenido datos;
  @override
  State<_VistaMedley> createState() => _VistaMedleyState();
}

class _VistaMedleyState extends State<_VistaMedley> {
  final _posicion = ValueNotifier<_PosicionMedley>((parte: 0, seccion: 0, avance: 0));
  // El progreso solo redibuja el mapa. Los bloques cambian al pasar a otra canción.
  final _activa = ValueNotifier<int>(0);
  void _actualizarActiva() => _activa.value = _posicion.value.parte;

  final _claves = <(int, int), GlobalKey>{};
  final _plegadas = <int>{};
  final _mapa = GlobalKey();
  bool _pendiente = false;
  int _viaje = 0;
  bool _navegando = false;
  GlobalKey _clave(int i, [int j = -1]) => _claves.putIfAbsent((i, j), () => GlobalKey());
  ScrollController get _scroll => widget.datos.scrollController;
  @override
  void initState() {
    super.initState();
    _posicion.addListener(_actualizarActiva);
    _scroll.addListener(_programar);
    _programar();
  }

  @override
  void didUpdateWidget(_VistaMedley oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.datos.scrollController != _scroll) {
      oldWidget.datos.scrollController.removeListener(_programar);
      _scroll.addListener(_programar);
    }
    if (_posicion.value.parte >= widget.partes.length) {
      _posicion.value = (parte: 0, seccion: 0, avance: 0);
    }
    _programar();
  }

  @override
  void dispose() {
    _scroll.removeListener(_programar);
    _posicion.dispose();
    _activa.dispose();
    super.dispose();
  }

  void _programar() {
    if (_pendiente) return;
    _pendiente = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendiente = false;
      if (mounted && !_navegando) _medir();
    });
  }

  double _y(GlobalKey key) {
    final caja = key.currentContext?.findRenderObject() as RenderBox?;
    return caja == null ? double.infinity : caja.localToGlobal(Offset.zero).dy;
  }

  void _medir() {
    final mapa = _mapa.currentContext?.findRenderObject() as RenderBox?;
    if (mapa == null || !_scroll.hasClients) return;
    final limite = mapa.localToGlobal(Offset(0, mapa.size.height)).dy + 1;
    var i = 0;
    while (i + 1 < widget.partes.length && _y(_clave(i + 1)) <= limite) {
      i++;
    }
    final p = widget.partes[i];
    var j = 0;
    for (final chip in p.chips) {
      if (_y(_clave(i, chip.indiceBloque)) <= limite) j = chip.indiceBloque;
    }
    final inicio = _y(_clave(i));
    final fin = _y(_clave(i, -2));
    final avance = fin > inicio ? ((limite - inicio) / (fin - inicio)).clamp(0.0, 1.0) : 0.0;
    _posicion.value = (parte: i, seccion: j, avance: avance);
  }

  Future<void> _ir(int i, [int j = -1]) async {
    final viaje = ++_viaje;
    _navegando = true;
    _posicion.value = (parte: i, seccion: j < 0 ? 0 : j, avance: 0);
    if (_plegadas.contains(i)) {
      setState(() => _plegadas.remove(i));
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted || viaje != _viaje) return;
    final destino = _clave(i, j).currentContext;
    if (destino != null && destino.mounted) {
      await Scrollable.ensureVisible(destino,
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
    if (!mounted || viaje != _viaje) return;
    _navegando = false;
    _medir();
  }

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context);
    final alto = 54 + escala.scale(11) * 1.45 + escala.scale(13) * 1.45 + escala.scale(12) * 1.5;
    final partes = widget.partes;
    final total = partes.where((p) => p.numero > 0).length;
    return LayoutBuilder(builder: (context, limites) {
      final espacio = limites.maxHeight - MediaQuery.paddingOf(context).top - 64 - alto;
      return CustomScrollView(controller: _scroll, slivers: [
        ...widget.inicio,
        SliverPersistentHeader(
            pinned: true,
            delegate: _MapaMedleyDelegate(
                alto,
                ValueListenableBuilder<_PosicionMedley>(
                    valueListenable: _posicion,
                    builder: (ctx, pos, _) =>
                        _MapaMedley(key: _mapa, partes: partes, pos: pos, ir: _ir)))),
        SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, p) in partes.indexed) ...[
                if (i > 0) _Conector(parte: p, anterior: partes[i - 1].tono),
                ValueListenableBuilder<int>(
                    valueListenable: _activa,
                    child: _cuerpo(i, p),
                    builder: (context, pos, cuerpo) => _BloqueParteMedley(
                        parte: p,
                        total: total,
                        activo: pos == i,
                        encabezado: _clave(i),
                        plegado: _plegadas.contains(i),
                        alternar: () {
                          setState(() {
                            if (!_plegadas.remove(i)) _plegadas.add(i);
                          });
                          _programar();
                        },
                        cuerpo: cuerpo!)),
                SizedBox(key: _clave(i, -2))
              ],
              SizedBox(height: (espacio - 60).clamp(0.0, limites.maxHeight))
            ])))
      ]);
    });
  }

  Widget _cuerpo(int i, ParteMedleyVista parte) {
    final datos = widget.datos;
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (j, b) in parte.bloques.indexed) ...[
            if (j > 0) const Divider(height: 1, thickness: 1),
            KeyedSubtree(
                key: _clave(i, j),
                child: b is BloqueRepeticion
                    ? _FilaRepeticion(
                        seccion: b.seccion, consecutivas: b.consecutivas, integrada: true)
                    : _SeccionWidget(
                        seccion: seccionDeBloque(b),
                        soloAcordes: b is BloqueSeccion && b.soloAcordes,
                        cancionId: datos.cancion.id,
                        cancionTitulo: datos.cancion.titulo,
                        mostrarAcordes: !datos.soloLetra,
                        escala: datos.escala,
                        notas: datos.notas
                            .where((n) => n.seccionEtiqueta == seccionDeBloque(b).etiqueta)
                            .toList(),
                        integrada: true))
          ]
        ]));
  }
}

class _MapaMedleyDelegate extends SliverPersistentHeaderDelegate {
  _MapaMedleyDelegate(this.alto, this.mapa);
  final double alto;
  final Widget mapa;
  @override
  double get minExtent => alto;
  @override
  double get maxExtent => alto;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => mapa;
  @override
  bool shouldRebuild(_MapaMedleyDelegate oldDelegate) =>
      oldDelegate.alto != alto || oldDelegate.mapa != mapa;
}

class _MapaMedley extends StatefulWidget {
  const _MapaMedley({super.key, required this.partes, required this.pos, required this.ir});
  final List<ParteMedleyVista> partes;
  final _PosicionMedley pos;
  final void Function(int, [int]) ir;
  @override
  State<_MapaMedley> createState() => _MapaMedleyState();
}

class _MapaMedleyState extends State<_MapaMedley> {
  final _pestana = GlobalKey(), _chip = GlobalKey();
  @override
  void didUpdateWidget(_MapaMedley anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.pos.parte != widget.pos.parte || anterior.pos.seccion != widget.pos.seccion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (final clave in [_pestana, _chip]) {
          final ctx = clave.currentContext;
          if (ctx == null) continue;
          Scrollable.maybeOf(ctx, axis: Axis.horizontal)?.position.ensureVisible(
              ctx.findRenderObject()!,
              alignment: .5,
              duration: const Duration(milliseconds: 170));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), c = t.colorScheme;
    final pos = widget.pos, partes = widget.partes;
    final parte = partes[pos.parte];
    Widget tab(int i) {
      final p = partes[i];
      final activa = i == pos.parte;
      final color = activa ? Colors.white : c.onSurface;
      return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
              key: activa ? _pestana : null,
              color: activa ? c.primary : c.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => widget.ir(i),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${p.numero} · ${p.tono}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11,
                                    height: 1.2,
                                    fontWeight: FontWeight.w700,
                                    color: color)),
                            Text(p.titulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 13,
                                    height: 1.3,
                                    fontWeight: FontWeight.w600,
                                    color: color)),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                                minHeight: 3,
                                value: activa ? pos.avance : 0,
                                color: Colors.white,
                                backgroundColor: activa ? Colors.white30 : c.outlineVariant)
                          ])))));
    }

    return Container(
        decoration: BoxDecoration(
            color: t.scaffoldBackgroundColor,
            border: Border(bottom: BorderSide(color: c.outlineVariant))),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          if (partes.length > 4)
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (var i = 0; i < partes.length; i++) SizedBox(width: 128, child: tab(i))
                ]))
          else
            Row(children: [
              for (var i = 0; i < partes.length; i++)
                Expanded(flex: i == pos.parte ? 12 : 10, child: tab(i))
            ]),
          Row(children: [
            Text('En ${parte.numero}:', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
            const SizedBox(width: 6),
            Expanded(
                child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final chip in parte.chips)
                        Builder(builder: (context) {
                          final activa = chip.indiceBloque == pos.seccion;
                          return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InkWell(
                                  key: activa ? _chip : null,
                                  onTap: () => widget.ir(pos.parte, chip.indiceBloque),
                                  child: Container(
                                      alignment: Alignment.center,
                                      constraints: const BoxConstraints(minHeight: 30),
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                      decoration: BoxDecoration(
                                          color: activa
                                              ? AppTheme.colorFichaAcorde(t.brightness)
                                              : c.surfaceContainerHigh,
                                          borderRadius: BorderRadius.circular(15)),
                                      child: Text(
                                          chip.conteo > 1
                                              ? '${chip.etiqueta} ×${chip.conteo}'
                                              : chip.etiqueta,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: activa
                                                  ? AppTheme.colorAcorde(t.brightness)
                                                  : c.onSurfaceVariant,
                                              fontWeight:
                                                  activa ? FontWeight.w700 : FontWeight.w500)))));
                        })
                    ])))
          ])
        ]));
  }
}

class _BloqueParteMedley extends StatelessWidget {
  const _BloqueParteMedley(
      {required this.parte,
      required this.total,
      required this.activo,
      required this.encabezado,
      required this.plegado,
      required this.alternar,
      required this.cuerpo});
  final ParteMedleyVista parte;
  final int total;
  final bool activo, plegado;
  final GlobalKey encabezado;
  final VoidCallback alternar;
  final Widget cuerpo;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), c = t.colorScheme;
    final azul = AppTheme.colorAcorde(t.brightness);
    return Material(
        color: t.brightness == Brightness.dark ? c.surfaceContainer : c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: activo ? c.primary : c.outlineVariant, width: activo ? 2 : 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Ink(
              key: encabezado,
              color: activo ? AppTheme.colorFichaAcorde(t.brightness) : c.surfaceContainerHigh,
              child: InkWell(
                  onTap: alternar,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(children: [
                        CircleAvatar(
                            radius: 17,
                            backgroundColor: activo ? c.primary : c.surface,
                            foregroundColor: activo ? Colors.white : c.onSurfaceVariant,
                            child: Text('${parte.numero}',
                                style: const TextStyle(fontWeight: FontWeight.w800))),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(parte.numero == 0 ? 'INTRO' : 'CANCIÓN ${parte.numero} DE $total',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: .8,
                                  color: activo ? azul : c.onSurfaceVariant)),
                          Text(parte.titulo,
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800, color: c.onSurface))
                        ])),
                        const SizedBox(width: 4),
                        Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                                color: c.surface, borderRadius: BorderRadius.circular(18)),
                            child: Text.rich(TextSpan(
                                text: 'Tono ',
                                style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                                children: [
                                  TextSpan(
                                      text: parte.tono,
                                      style: TextStyle(
                                          fontSize: 14, fontWeight: FontWeight.w800, color: azul))
                                ]))),
                        if (plegado) const Icon(Icons.expand_more, size: 18)
                      ])))),
          if (!plegado) cuerpo
        ]));
  }
}

class _Conector extends StatelessWidget {
  const _Conector({required this.parte, required this.anterior});
  final ParteMedleyVista parte;
  final String anterior;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), c = t.colorScheme;
    return Padding(
        padding: const EdgeInsets.fromLTRB(30, 8, 8, 8),
        child: Row(children: [
          Container(width: 2, height: 28, color: c.outlineVariant),
          const SizedBox(width: 12),
          Expanded(
              child: Text.rich(TextSpan(
                  text: 'Sigue ',
                  style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                  children: [
                TextSpan(
                    text: '${parte.numero} · ${parte.titulo}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                if (anterior != parte.tono)
                  TextSpan(
                      text: ' · cambia a ${parte.tono}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: AppTheme.colorAcorde(t.brightness)))
              ])))
        ]));
  }
}
