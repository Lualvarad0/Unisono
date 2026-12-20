part of 'editor_simple_screen.dart';

typedef _Objetivo = ({LineaEditable linea, int indice, String palabra});

class _PasoAcordes extends StatefulWidget {
  const _PasoAcordes(this.editor);
  final _EditorSimpleScreenState editor;
  @override
  State<_PasoAcordes> createState() => _PasoAcordesState();
}

class _PasoAcordesState extends State<_PasoAcordes> {
  _EditorSimpleScreenState get editor => widget.editor;
  final claves = <_Objetivo, GlobalKey>{};
  _Objetivo? activo;
  AcordeEnLetra? seleccionado;
  String? elegido;
  Color get tinta => AppTheme.colorAcorde(Theme.of(context).brightness);
  List<_Objetivo> palabras(LineaEditable l) => l.conCifrado || l.soloAcordes
      ? []
      : [
          for (final m in RegExp(r'\S+').allMatches(l.letra))
            (linea: l, indice: m.start, palabra: m[0]!)
        ];
  List<AcordeEnLetra> de(_Objetivo p) => p.linea.acordes
      .where((a) => p.palabra.isEmpty
          ? a.indice == p.indice
          : a.indice >= p.indice && a.indice < p.indice + p.palabra.length)
      .toList();
  void enfocar(_Objetivo p) {
    activo = p;
    seleccionado = de(p).firstOrNull;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = claves[p]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .45);
    });
  }

  void poner(String nota) {
    elegido = nota;
    final p = activo;
    if (p == null) return;
    if (seleccionado == null) {
      seleccionado = AcordeEnLetra(p.indice, nota);
      p.linea.colocar(seleccionado!, p.indice);
    } else {
      seleccionado!.acorde = nota;
    }
  }

  Widget mas() => const Punteado(
      SizedBox.square(dimension: 26, child: Icon(Icons.add, size: 18)));

  Future<void> lupa(_Objetivo p, String nota, {bool mover = false}) async {
    setState(() {
      if (activo != p) enfocar(p);
    });
    final origen = mover ? seleccionado : null;
    final letras = <int, String>{};
    var i = p.indice;
    for (final letra in p.palabra.characters) {
      letras[i] = letra;
      i += letra.length;
    }
    final destino = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                      origen == null
                          ? 'Colocar $nota'
                          : 'Mover ${origen.acorde}',
                      style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 18),
                  Wrap(runSpacing: 10, children: [
                    for (final e in letras.entries)
                      Builder(builder: (_) {
                        final a =
                            de(p).where((a) => a.indice == e.key).firstOrNull;
                        return InkWell(
                            onTap: a != null && a != origen
                                ? null
                                : () => Navigator.pop(ctx, e.key),
                            child: Container(
                                constraints: const BoxConstraints(minWidth: 44),
                                padding: const EdgeInsets.all(4),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      a == null
                                          ? mas()
                                          : Text(a.acorde,
                                              style: TextStyle(
                                                  color: tinta,
                                                  fontWeight: FontWeight.bold)),
                                      Text(e.value,
                                          style: const TextStyle(fontSize: 30))
                                    ])));
                      })
                  ]),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cerrar'))
                ]))));
    if (mounted && destino != null)
      setState(() {
        seleccionado = origen ?? AcordeEnLetra(destino, nota);
        p.linea.colocar(seleccionado!, destino);
      });
  }

  Widget objetivo(_Objetivo p, String nota) {
    final activa = activo == p;
    final c = Theme.of(context).colorScheme;
    final acordes = de(p);
    return InkWell(
        key: claves.putIfAbsent(p, () => GlobalKey()),
        onTap: () => setState(() {
              enfocar(p);
              if (acordes.isEmpty) poner(nota);
            }),
        onLongPress: p.palabra.isEmpty ? null : () => lupa(p, nota),
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
            constraints: const BoxConstraints(minHeight: 48, minWidth: 40),
            decoration: BoxDecoration(
                color: activa ? c.primary.withValues(alpha: .09) : null,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    width: 2, color: activa ? c.primary : Colors.transparent)),
            child: p.palabra.isEmpty && acordes.isEmpty
                ? Column(mainAxisSize: MainAxisSize.min, children: [mas()])
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Text(acordes.map((a) => a.acorde).join(' · '),
                            style: TextStyle(
                                color: tinta,
                                fontWeight: FontWeight.w800,
                                height: 1.35)),
                        Text(p.palabra, style: const TextStyle(fontSize: 17))
                      ])));
  }

  Widget fila(List<Widget> children) => SingleChildScrollView(
      scrollDirection: Axis.horizontal, child: Row(children: children));
  @override
  Widget build(BuildContext context) {
    final secciones = editor._secciones;
    final etiquetas = editor._etiquetas();
    final todos = [
      for (final s in secciones)
        for (final l in s.lineas) ...palabras(l)
    ];
    final p = activo;
    final parte =
        secciones.where((s) => s.lineas.contains(p?.linea)).firstOrNull;
    final tono = parte == null ? editor._tono : editor._efectivo(parte);
    final nota = elegido ?? tono;
    final posicion = p == null ? -1 : todos.indexOf(p);
    final disponibles = p == null ? <AcordeEnLetra>[] : de(p);
    final usados = editor._usados(secciones);
    final proximo = [...todos.skip(posicion + 1), ...todos.take(posicion + 1)]
        .where((q) => de(q).isEmpty)
        .firstOrNull;
    final c = Theme.of(context).colorScheme;
    return Column(children: [
      Expanded(
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in secciones)
                      TarjetaFlotante(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(etiquetas[s]!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                for (final l in s.lineas)
                                  if (l.conCifrado || l.soloAcordes)
                                    Text(l.construir().toChordPro())
                                  else if (l.letra.isNotEmpty)
                                    Wrap(children: [
                                      for (final q in palabras(l))
                                        objetivo(
                                            q, elegido ?? editor._efectivo(s)),
                                      objetivo((
                                        linea: l,
                                        indice: l.letra.length,
                                        palabra: ''
                                      ), elegido ?? editor._efectivo(s))
                                    ])
                              ]))
                  ]))),
      ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .43),
          child: Material(
              elevation: 8,
              color: c.surface,
              child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Expanded(
                          child: Text(
                              p == null
                                  ? 'Elige un acorde y toca una palabra'
                                  : p.palabra.isEmpty
                                      ? 'Final de línea'
                                      : 'Acorde para «${p.palabra}» · ${posicion + 1} de ${todos.length}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis)),
                      TextButton.icon(
                          icon: const Icon(Icons.expand_more),
                          label: Text('Tono $tono'),
                          onPressed: () async {
                            await editor._cambiar(
                                parte: parte != null &&
                                        (parte.tonoController.text.isNotEmpty ||
                                            tono != editor._tono)
                                    ? parte
                                    : null);
                            if (mounted)
                              setState(() {
                                activo = null;
                                seleccionado = null;
                                elegido = null;
                                claves.clear();
                              });
                          })
                    ]),
                    if (p != null &&
                        p.palabra.isNotEmpty &&
                        disponibles.isNotEmpty)
                      fila([
                        Text(
                            '«${p.palabra}» tiene ${disponibles.length} ${disponibles.length == 1 ? "acorde" : "acordes"}: '),
                        for (final a in disponibles)
                          OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                      color: a == seleccionado
                                          ? c.primary
                                          : c.outlineVariant,
                                      width: a == seleccionado ? 2 : 1)),
                              onPressed: () => setState(() => seleccionado = a),
                              child: Text(
                                  '${a.acorde} en «${p.palabra.substring(a.indice - p.indice).characters.take(3)}»')),
                        TextButton(
                            onPressed: () => lupa(p, nota),
                            child: const Text('+ Acorde'))
                      ]),
                    fila([
                      for (final a in paletaPara(tono: tono, usados: usados))
                        Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                    backgroundColor:
                                        a == (seleccionado?.acorde ?? nota)
                                            ? c.primaryContainer
                                            : null,
                                    foregroundColor: tinta,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10),
                                    minimumSize: const Size(48, 44)),
                                onPressed: () => setState(() => poner(a)),
                                child: Text(a,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16))))
                    ]),
                    fila([
                      TextButton(
                          onPressed: p == null || p.palabra.isEmpty
                              ? null
                              : () => lupa(p, nota, mover: true),
                          child: const Text('Mover')),
                      TextButton(
                          onPressed: seleccionado == null
                              ? null
                              : () => setState(() {
                                    p!.linea.acordes.remove(seleccionado);
                                    seleccionado = de(p).firstOrNull;
                                  }),
                          child: const Text('Quitar',
                              style: TextStyle(color: Color(0xffc9344f)))),
                      TextButton(
                          onPressed: proximo == null
                              ? null
                              : () => setState(() => enfocar(proximo)),
                          child: const Text('Siguiente →'))
                    ])
                  ]))))
    ]);
  }
}
