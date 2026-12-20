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
  LineaEditable? instrumento;
  List<String>? compas;
  int ranura = 0;
  void activar(LineaEditable? l, List<String>? c) {
    instrumento = l;
    compas = c;
    ranura = 0;
    activo = null;
    seleccionado = null;
  }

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
    activar(null, null);
    activo = p;
    seleccionado = de(p).firstOrNull;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = claves[p]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .45);
    });
  }

  void poner(String nota) {
    elegido = nota;
    if (compas != null) {
      compas![ranura] = nota;
      return;
    }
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
    if (mounted && destino != null) {
      setState(() {
        seleccionado = origen ?? AcordeEnLetra(destino, nota);
        p.linea.colocar(seleccionado!, destino);
      });
    }
  }

  Widget fragmentos(_Objetivo p, List<AcordeEnLetra> notas) {
    final trozo = LineaEditable(p.palabra);
    for (final a in notas) {
      trozo.acordes.add(AcordeEnLetra(a.indice - p.indice, a.acorde));
    }
    return LineaChordProWidget(
        linea: trozo.construir(), tamanoLetra: 17, tamanoAcorde: 14);
  }

  String pista(_Objetivo p, AcordeEnLetra a) {
    final resto = p.palabra.substring(a.indice - p.indice).characters;
    return resto.take(resto.length > 3 ? 2 : 3).toString();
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
                : acordes.any((a) => a.indice != p.indice)
                    ? fragmentos(p, acordes)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Text(acordes.map((a) => a.acorde).join(' · '),
                                style: TextStyle(
                                    color: tinta,
                                    fontWeight: FontWeight.w800,
                                    height: 1.35)),
                            Text(p.palabra,
                                style: const TextStyle(fontSize: 17))
                          ])));
  }

  Widget cuadros(_SeccionEditable s, LineaEditable l, String tono) {
    final c = Theme.of(context).colorScheme;
    final etiqueta = s.nombre ?? _nombreTipo[s.tipo]!;
    void agregar() {
      final nuevo = [elegido ?? tono];
      l.compases.add(nuevo);
      activar(l, nuevo);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (_, limites) {
        final ancho = (limites.maxWidth - 18) / 4;
        return Wrap(spacing: 6, runSpacing: 6, children: [
          for (final grupo in l.compases)
            InkWell(
                onTap: () => setState(() => activar(l, grupo)),
                child: Container(
                    width: ancho,
                    height: 58,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color:
                                compas == grupo ? c.primary : c.outlineVariant,
                            width: compas == grupo ? 2 : 1),
                        color: compas != grupo
                            ? c.surface
                            : Theme.of(context).brightness == Brightness.dark
                                ? c.primaryContainer
                                : const Color(0xfff3f7ff)),
                    child: FittedBox(
                        child: Text(grupo.join('  '),
                            style: TextStyle(
                                color: tinta,
                                fontSize: 18,
                                fontWeight: FontWeight.w800))))),
          InkWell(
              onTap: () => setState(agregar),
              child: Punteado(SizedBox(
                  width: ancho, height: 58, child: const Icon(Icons.add))))
        ]);
      }),
      Text(
          'Cada cuadro es un compás de ${editor.widget.compas}. Un compás puede llevar de 1 a 3 acordes.',
          style: Theme.of(context).textTheme.bodySmall),
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        ActionChip(
            backgroundColor: const Color(0xfffff1e3),
            label: Text('↻ ×${l.repeticiones}',
                style: const TextStyle(color: Color(0xff8f4a0a))),
            onPressed: () =>
                setState(() => l.repeticiones = l.repeticiones % 4 + 1)),
        Text(etiqueta == 'Intro' ? ' Repetir la intro' : ' Repetir la línea'),
        TextButton(
            onPressed: () => setState(() {
                  final n = 4 - l.compases.length % 4;
                  for (var i = 0; i < n; i++) {
                    agregar();
                  }
                }),
            child: const Text('+ Fila')),
        IconButton(
            tooltip: 'Eliminar fila de compases',
            onPressed: () async {
              if (l.compases.isNotEmpty &&
                  !await confirmar(context,
                      titulo: '¿Eliminar los compases?',
                      mensaje: 'Se quitarán todos los compases de esta línea.',
                      textoConfirmar: 'Eliminar',
                      textoCancelar: 'Cancelar')) {
                return;
              }
              if (mounted) {
                setState(() {
                  s.lineas.remove(l);
                  activar(null, null);
                });
              }
            },
            icon: const Icon(Icons.delete_outline))
      ])
    ]);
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
    final parte = secciones
        .where((s) => s.lineas.contains(instrumento ?? p?.linea))
        .firstOrNull;
    final tono = parte == null ? editor._tono : editor._efectivo(parte);
    final nota = elegido ?? tono;
    final posicion = p == null ? -1 : todos.indexOf(p);
    final disponibles = p == null ? <AcordeEnLetra>[] : de(p);
    final usados = editor._usados(secciones);
    final sugerencia =
        usados.length >= 5 ? sugerirTono(usados, editor._tono) : null;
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
                    if (sugerencia != null &&
                        secciones.every((s) => s.tonoController.text.isEmpty))
                      TextButton(
                          onPressed: () async {
                            await editor._cambiar(sugerido: sugerencia);
                            if (mounted) {
                              setState(() {
                                activar(null, null);
                                elegido = null;
                                claves.clear();
                              });
                            }
                          },
                          child: Text(
                              '¿La canción está en $sugerencia? Revisar tono')),
                    for (final s in secciones)
                      TarjetaFlotante(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (s.parte != null)
                                  Text(s.parte!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall),
                                Text(etiquetas[s]!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                for (final l in s.lineas)
                                  if (l.soloAcordes)
                                    cuadros(s, l, editor._efectivo(s))
                                  else if (l.conCifrado)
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
                                    ]),
                                TextButton(
                                    onPressed: () => setState(() {
                                          final l = LineaEditable.soloAcordes();
                                          s.lineas.add(l);
                                          final grupo = [
                                            elegido ?? editor._efectivo(s)
                                          ];
                                          l.compases.add(grupo);
                                          activar(l, grupo);
                                        }),
                                    child:
                                        const Text('+ Línea de solo acordes'))
                              ]))
                  ]))),
      ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .39),
          child: Material(
              elevation: 8,
              color: c.surface,
              child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Expanded(
                          child: Text(
                              compas != null
                                  ? 'Compás ${instrumento!.compases.indexOf(compas!) + 1}'
                                  : p == null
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
                            if (mounted) {
                              setState(() {
                                activar(null, null);
                                elegido = null;
                                claves.clear();
                              });
                            }
                          })
                    ]),
                    if (compas != null)
                      fila([
                        for (final (i, a) in compas!.indexed)
                          ficha('${i + 1}.º $a', i == ranura,
                              () => setState(() => ranura = i)),
                        if (compas!.length < 3)
                          TextButton(
                              onPressed: () => setState(() {
                                    ranura = compas!.length;
                                    compas!.add(nota);
                                  }),
                              child: Text('Dividir en ${compas!.length + 1}'))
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
                                  minimumSize: const Size(44, 44),
                                  side: BorderSide(
                                      color: a == seleccionado
                                          ? c.primary
                                          : c.outlineVariant,
                                      width: a == seleccionado ? 2 : 1)),
                              onPressed: () => setState(() => seleccionado = a),
                              child: Text('${a.acorde} en «${pista(p, a)}»')),
                        if (p.palabra.isNotEmpty)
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
                          onPressed: () async {
                            final valor = await showModalBottomSheet<String>(
                                context: context,
                                useSafeArea: true,
                                isScrollControlled: true,
                                sheetAnimationStyle:
                                    MediaQuery.disableAnimationsOf(context)
                                        ? AnimationStyle.noAnimation
                                        : null,
                                builder: (_) => OtroAcorde(compas?[ranura] ??
                                    seleccionado?.acorde ??
                                    nota));
                            if (mounted && valor != null) {
                              setState(() => poner(valor));
                            }
                          },
                          child: const Text('Otro…')),
                      TextButton(
                          onPressed: p == null || p.palabra.isEmpty
                              ? null
                              : () => lupa(p, nota, mover: true),
                          child: const Text('Mover')),
                      TextButton(
                          onPressed: compas != null
                              ? () => setState(() {
                                    compas!.removeAt(ranura);
                                    ranura = 0;
                                    if (compas!.isEmpty) {
                                      instrumento!.compases.remove(compas);
                                      activar(null, null);
                                    }
                                  })
                              : seleccionado == null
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
