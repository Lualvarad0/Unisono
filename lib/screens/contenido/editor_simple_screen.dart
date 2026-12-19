import 'package:app_alabanzas/widgets/acciones_dialogo.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';
import 'package:flutter/material.dart';

import 'package:app_alabanzas/models/chordpro/chordpro_modelo.dart';
import 'package:app_alabanzas/services/chordpro/chordpro_parser.dart';
import 'package:app_alabanzas/services/chordpro/editor_simple.dart';
import '../../services/chordpro/acorde.dart';
import '../../services/chordpro/paleta_acordes.dart';
import '../../core/theme/app_theme.dart';
import 'detalle_alabanza_screen.dart';
import 'controles_alabanza.dart';

const _nombreTipo = {
  TipoSeccion.verso: 'Verso',
  TipoSeccion.preCoro: 'Pre-coro',
  TipoSeccion.coro: 'Coro',
  TipoSeccion.puente: 'Puente',
  TipoSeccion.tag: 'Tag',
  TipoSeccion.otra: 'Verso',
};

class EditorSimpleScreen extends StatefulWidget {
  const EditorSimpleScreen(
      {super.key,
      this.contenidoInicial = '',
      this.tonoInicial = 'C',
      this.onTono});

  final String contenidoInicial;
  final String tonoInicial;
  final ValueChanged<String>? onTono;

  @override
  State<EditorSimpleScreen> createState() => _EditorSimpleScreenState();
}

class _EditorSimpleScreenState extends State<EditorSimpleScreen> {
  final List<_SeccionEditable> _secciones = [];

  @override
  void initState() {
    super.initState();
    if (widget.contenidoInicial.trim().isNotEmpty) {
      final parseado = ChordProParser.parse(widget.contenidoInicial);
      for (final seccion in parseado.secciones) {
        _secciones.add(_SeccionEditable.desde(seccion));
      }
    }
    if (_secciones.isEmpty) {
      _secciones.add(_SeccionEditable(tipo: TipoSeccion.verso));
    }
  }

  @override
  void dispose() {
    for (final s in _secciones) {
      s.dispose();
    }
    super.dispose();
  }

  /// Agrega la tarjeta directo, sin preguntar el tipo antes — es el paso
  /// que más se repite al cargar una canción, así que no amerita un
  /// selector aparte. El tipo que sugiere es "lo que suele seguir" (un
  /// Verso después de un Coro, Coro después de un Verso/Pre-Coro) y se
  /// puede cambiar al toque desde la tarjeta misma si no adivinó bien.
  void _agregarSeccion() {
    final ultimo = _secciones.isEmpty ? null : _secciones.last.tipo;
    final sugerido = switch (ultimo) {
      TipoSeccion.coro => TipoSeccion.verso,
      TipoSeccion.verso || TipoSeccion.preCoro => TipoSeccion.coro,
      _ => TipoSeccion.verso,
    };
    setState(() {
      _secciones.add(_SeccionEditable(
          tipo: sugerido, parte: _secciones.lastOrNull?.parte));
    });
  }

  /// Cambia solo el tramo hasta el próximo título ya existente.
  void _asignarParte(int indice, String? titulo) {
    final previa = _secciones[indice].parte;
    setState(() {
      for (var i = indice;
          i < _secciones.length && _secciones[i].parte == previa;
          i++) {
        _secciones[i].parte = titulo;
      }
    });
  }

  Future<void> _pedirParte(int indice, {bool editar = false}) async {
    var titulo = editar ? _secciones[indice].parte! : '';
    final valor = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (context, actualizar) {
              void guardar() {
                final limpio = titulo.trim().replaceAll(RegExp(r'\s+'), ' ');
                if (limpio.isNotEmpty) Navigator.pop(ctx, limpio);
              }

              return AlertDialog(
                  scrollable: true,
                  title: EncabezadoDialogo(
                      editar ? 'Editar título' : 'Nueva canción del medley'),
                  content: TextFormField(
                      initialValue: titulo,
                      autofocus: true,
                      decoration: const InputDecoration(
                          labelText: 'Título de la canción'),
                      onChanged: (t) => actualizar(() => titulo = t),
                      onFieldSubmitted: (_) => guardar()),
                  actions: [
                    AccionesDialogo(
                        textoSecundario: 'Cancelar',
                        onSecundario: () => Navigator.pop(ctx),
                        textoPrimario: 'Guardar',
                        onPrimario: titulo.trim().isEmpty ? null : guardar)
                  ]);
            }));
    if (mounted && valor != null) _asignarParte(indice, valor);
  }

  void _duplicarSeccion(_SeccionEditable seccion) {
    setState(() {
      final indice = _secciones.indexOf(seccion);
      _secciones.insert(indice + 1, _SeccionEditable.duplicadaDe(seccion));
    });
  }

  void _quitarSeccion(_SeccionEditable seccion) {
    setState(() {
      _cerrar();
      seccion.dispose();
      _secciones.remove(seccion);
    });
  }

  void _reordenarSecciones(int viejo, int nuevo) {
    // `onReorderItem` (a diferencia de `onReorder`, deprecado) ya entrega
    // `nuevo` ajustado por el hueco que deja sacar el elemento de
    // `viejo` — mismo criterio que ya usa el setlist de Actividad.
    setState(() {
      final seccion = _secciones.removeAt(viejo);
      _secciones.insert(nuevo, seccion);
    });
  }

  late String _tono = widget.tonoInicial;
  bool _previa = false;

  final _ignorados = <String>{};
  _LineaEditable? _seleccion;
  _LineaEditable? _editando;
  int _indice = 0;
  void _cerrar() {
    _seleccion = null;
    _editando = null;
  }

  List<String> _usados(Iterable<_SeccionEditable> partes) => [
        for (final s in partes)
          for (final l in s.lineas) ...l.acordes
      ];
  String _efectivo(_SeccionEditable s) {
    for (final parte
        in _secciones.take(_secciones.indexOf(s) + 1).toList().reversed) {
      if (parte.tonoController.text.isNotEmpty) {
        return parte.tonoController.text;
      }
    }
    return _tono;
  }

  Future<void> _cambiar({_SeccionEditable? parte, String? sugerido}) async {
    final origen = parte == null ? _tono : _efectivo(parte);
    final partes = parte == null ? _secciones : [parte];
    final cambio = await elegirCambio(
        context, origen, _usados(partes).isNotEmpty,
        sugerido: sugerido);
    if (!mounted || cambio == null) return;
    setState(() {
      if (cambio.transponer) {
        final n = indiceTono(cambio.tono) - indiceTono(origen);
        for (final s in partes) {
          for (final l in s.lineas) {
            if (l.conCifrado) {
              l.letraController.text = l.construir().transponer(n).toChordPro();
            }
            l.acordesPorPosicion
                .updateAll((i, a) => Acorde.parse(a).transponer(n).toString());
          }
          if (s.tonoController.text.isNotEmpty) {
            s.tonoController.text =
                Acorde.parse(s.tonoController.text).transponer(n).toString();
          }
        }
      }
      if (parte == null) {
        _tono = cambio.tono;
      } else {
        parte.tonoController.text = cambio.tono;
      }
    });
  }

  Map<_SeccionEditable, String> _etiquetas() {
    final conteoPorTipo = <TipoSeccion, int>{};
    final resultado = <_SeccionEditable, String>{};
    String? parte;
    for (final s in _secciones) {
      if (s.parte != parte) {
        parte = s.parte;
        conteoPorTipo.clear();
      }
      if (s.nombre != null && s.tipo == TipoSeccion.verso) {
        resultado[s] = s.nombre!;
        continue;
      }
      final ocurrencia = (conteoPorTipo[s.tipo] ?? 0) + 1;
      conteoPorTipo[s.tipo] = ocurrencia;
      resultado[s] = s.nombre ?? '${_nombreTipo[s.tipo]} $ocurrencia';
    }
    return resultado;
  }

  CancionChordPro _construir() {
    final etiquetas = _etiquetas();
    final secciones = <SeccionChordPro>[];
    for (final s in _secciones) {
      final lineas = s.lineas
          .where((l) =>
              l.acordesPorPosicion.isNotEmpty ||
              l.letraController.text.trim().isNotEmpty)
          .map((l) => l.construir())
          .toList();
      if (lineas.isEmpty) continue;
      final tono = s.tonoController.text.trim();
      secciones.add(
        SeccionChordPro(
          tipo: s.tipo,
          parte: s.parte,
          etiqueta: etiquetas[s]!,
          lineas: lineas,
          tonoBase: tono.isEmpty ? null : tono,
        ),
      );
    }
    return CancionChordPro(secciones: secciones);
  }

  void _confirmar() {
    widget.onTono?.call(_tono);
    Navigator.of(context).pop(_construir().toChordPro());
  }

  /// `PopScope` intercepta la flecha de atrás del AppBar (usa
  /// `Navigator.maybePop`) y el back del sistema — pero no los `pop()`
  /// directos como el de `_confirmar()` de arriba, así que tocar "Listo"
  /// sigue cerrando sin pasar por acá. Sin esto, perder lo que se
  /// escribió era con un solo toque de más: no había forma de volver
  /// atrás por error y darse cuenta.
  Future<void> _confirmarSalirSinGuardar() async {
    if (_tono == widget.tonoInicial &&
        _construir().toChordPro() == widget.contenidoInicial) {
      Navigator.of(context).pop();
      return;
    }
    final descartar = await confirmar(context,
        titulo: '¿Descartar los cambios?',
        mensaje:
            'La letra y los acordes que escribiste en esta pantalla todavía no se guardaron en la canción.',
        textoCancelar: 'Seguir editando',
        textoConfirmar: 'Descartar',
        tipo: TipoDialogo.destructivo);
    if (descartar && mounted) Navigator.of(context).pop();
  }

  List<({int inicio, String palabra})> _palabrasDe(_LineaEditable linea) =>
      linea.conCifrado
          ? []
          : [
              for (final m
                  in RegExp(r'\S+').allMatches(linea.letraController.text))
                (inicio: m.start, palabra: m.group(0)!),
            ];
  Future<void> _pegarLetra(_SeccionEditable seccion) async {
    final lineas = await showDialog<List<String>>(
      context: context,
      builder: (_) => const _DialogoPegarLetra(),
    );
    if (!mounted || lineas == null || lineas.isEmpty) return;
    // Si la sección todavía está vacía (el placeholder inicial sin tocar),
    // el bloque pegado la reemplaza en vez de sumarse después — si no,
    // cualquiera que pegue como primer paso terminaría con una línea en
    // blanco suelta arriba de todo.
    final estaVacia = seccion.lineas.length == 1 &&
        seccion.lineas.first.letraController.text.trim().isEmpty &&
        seccion.lineas.first.acordesPorPosicion.isEmpty;
    if (estaVacia) {
      seccion.lineas.first.dispose();
      seccion.lineas.clear();
    }
    for (final linea in lineas) {
      seccion.lineas.add(_LineaEditable(letra: linea));
    }
    setState(_cerrar);
  }

  Future<String?> _otro([String? actual]) => showDialog<String>(
      context: context,
      builder: (_) => _DialogoAcordeSuelto(valorInicial: actual));

  void _seleccionar(_LineaEditable l, int i) {
    setState(() {
      _editando = null;
      _seleccion = l;
      _indice = i;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = l.clave.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            alignment: .45, duration: const Duration(milliseconds: 180));
      }
    });
  }

  Widget _barra(List<String> usados) {
    final l = _seleccion!;
    final s = _secciones.firstWhere((s) => s.lineas.contains(l));
    final palabras = _palabrasDe(l);
    final p = palabras[_indice];
    final actual = l.acordesPorPosicion[p.inicio];
    final tono = _efectivo(s);
    final c = Theme.of(context).colorScheme;
    void avanzar([String? acorde]) {
      if (acorde != null) l.acordesPorPosicion[p.inicio] = acorde;
      if (_indice + 1 < palabras.length) {
        _seleccionar(l, _indice + 1);
        return;
      }
      for (final siguiente in s.lineas.skip(s.lineas.indexOf(l) + 1)) {
        if (_palabrasDe(siguiente).isNotEmpty) {
          _seleccionar(siguiente, 0);
          return;
        }
      }
      setState(_cerrar);
    }

    return Material(
        elevation: 8,
        color: c.surface,
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.outlineVariant))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                    child: Text('Acorde para «${p.palabra}»',
                        overflow: TextOverflow.ellipsis)),
                ficha(
                    'Tono $tono',
                    false,
                    () => _cambiar(
                        parte: s.tonoController.text.isNotEmpty || tono != _tono
                            ? s
                            : null)),
                IconButton(
                    onPressed: () => setState(_cerrar),
                    icon: const Icon(Icons.close))
              ]),
              SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final a in paletaPara(tono: tono, usados: usados))
                      Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(52, 44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                  backgroundColor:
                                      a == actual ? c.primary : null,
                                  foregroundColor: a == actual
                                      ? Colors.white
                                      : AppTheme.colorAcorde(
                                          Theme.of(context).brightness)),
                              onPressed: () => avanzar(a),
                              child: Text(a,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800))))
                  ])),
              Wrap(alignment: WrapAlignment.spaceBetween, children: [
                TextButton(
                    onPressed: () async {
                      final a = await _otro(actual);
                      if (mounted && a != null) avanzar(a);
                    },
                    child: const Text('Otro acorde…')),
                TextButton(
                    onPressed: actual == null
                        ? null
                        : () => setState(
                            () => l.acordesPorPosicion.remove(p.inicio)),
                    child: const Text('Quitar')),
                TextButton(
                    onPressed: () => avanzar(),
                    child: const Text('Siguiente →'))
              ])
            ])));
  }

  Widget _linea(_SeccionEditable s, _LineaEditable l) {
    final tema = Theme.of(context), c = tema.colorScheme;
    final palabras = _palabrasDe(l);
    final texto =
        _editando == l || palabras.isEmpty && l.acordesPorPosicion.isEmpty;
    void terminar() {
      if (mounted && _editando == l) setState(() => _editando = null);
    }

    void editar() => setState(() {
          _seleccion = null;
          _editando = l;
        });
    return Row(key: l.clave, children: [
      Expanded(
          child: texto
              ? Focus(
                  onFocusChange: (f) {
                    if (!f) terminar();
                  },
                  child: TextField(
                      controller: l.letraController,
                      autofocus: l == _editando,
                      onTap: editar,
                      onSubmitted: (_) => terminar(),
                      decoration:
                          const InputDecoration(hintText: 'Escribe una línea')))
              : Wrap(crossAxisAlignment: WrapCrossAlignment.end, children: [
                  if (palabras.isEmpty)
                    for (final e in l.acordesPorPosicion.entries)
                      TextButton(
                          onPressed: () async {
                            final a = await _otro(e.value);
                            if (mounted && a != null) {
                              setState(() => l.acordesPorPosicion[e.key] = a);
                            }
                          },
                          child: Text(e.value)),
                  for (final (i, p) in palabras.indexed)
                    Builder(builder: (ctx) {
                      final activa = _seleccion == l && _indice == i;
                      return InkWell(
                          onTap: () => _seleccionar(l, i),
                          child: Container(
                              constraints: const BoxConstraints(
                                  minWidth: 44, minHeight: 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      width: 2,
                                      color: activa
                                          ? c.primary
                                          : Colors.transparent),
                                  color: activa
                                      ? c.primary.withValues(alpha: .1)
                                      : null),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(l.acordesPorPosicion[p.inicio] ?? '',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.colorAcorde(
                                                tema.brightness))),
                                    Text(p.palabra,
                                        style: const TextStyle(fontSize: 17))
                                  ])));
                    })
                ])),
      if (!texto && palabras.isNotEmpty)
        IconButton(
            onPressed: editar, icon: const Icon(Icons.edit_outlined, size: 18)),
      IconButton(
          tooltip: 'Quitar línea',
          onPressed: () => setState(() {
                _cerrar();
                s.lineas.remove(l);
                l.dispose();
              }),
          icon: const Icon(Icons.remove_circle_outline, size: 18))
    ]);
  }

  Future<void> _menu(_SeccionEditable s, String opcion) async {
    switch (opcion) {
      case 'Empieza una nueva canción del medley…':
        await _pedirParte(_secciones.indexOf(s));
      case 'Duplicar':
        _duplicarSeccion(s);
      case 'Quitar':
        _quitarSeccion(s);
      case 'Esta parte cambia de tono…':
        await _cambiar(parte: s);
      case 'Renombrar':
        var nombre = s.nombre ?? _etiquetas()[s]!;
        final valor = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('Renombrar'),
                    content: TextFormField(
                        initialValue: nombre, onChanged: (t) => nombre = t),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, nombre.trim()),
                          child: const Text('Listo'))
                    ]));
        if (valor != null && mounted) {
          setState(() => s.nombre = valor.isEmpty ? null : valor);
        }
    }
  }

  Widget _tarjeta(int i, String etiqueta) {
    final s = _secciones[i], c = Theme.of(context).colorScheme;
    return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.outlineVariant),
            borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            ReorderableDragStartListener(
                index: i,
                child: const SizedBox.square(
                    dimension: 44, child: Icon(Icons.drag_indicator))),
            Expanded(
                child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final t in [
                        'Verso',
                        'Coro',
                        'Pre-coro',
                        'Puente',
                        'Intro',
                        'Tag',
                        'Final'
                      ])
                        ficha(
                            t,
                            (s.nombre == 'Intro' || s.nombre == 'Final'
                                    ? s.nombre
                                    : _nombreTipo[s.tipo]) ==
                                t,
                            () => setState(() {
                                  final tipo = _nombreTipo.keys
                                      .where((k) => _nombreTipo[k] == t)
                                      .firstOrNull;
                                  s.tipo = tipo ?? TipoSeccion.verso;
                                  s.nombre = tipo == null ? t : null;
                                }))
                    ]))),
            PopupMenuButton<String>(
                onSelected: (v) => _menu(s, v),
                itemBuilder: (_) => [
                      for (final v in [
                        'Empieza una nueva canción del medley…',
                        'Duplicar',
                        'Esta parte cambia de tono…',
                        'Renombrar',
                        if (_secciones.length > 1) 'Quitar'
                      ])
                        PopupMenuItem(value: v, child: Text(v))
                    ])
          ]),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(etiqueta, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (s.tonoController.text.isNotEmpty)
              InputChip(
                  label: Text('Tono ${s.tonoController.text}'),
                  onPressed: () => _cambiar(parte: s),
                  deleteButtonTooltipMessage: 'Quitar cambio de tono',
                  onDeleted: () => setState(s.tonoController.clear))
          ]),
          for (final l in s.lineas) _linea(s, l),
          Wrap(children: [
            TextButton(
                onPressed: () => setState(() {
                      _seleccion = null;
                      final l = _LineaEditable();
                      s.lineas.add(l);
                      _editando = l;
                    }),
                child: const Text('+ Línea')),
            TextButton(
                onPressed: () async {
                  final a = await _otro();
                  if (mounted && a != null) {
                    setState(() {
                      _cerrar();
                      s.lineas.add(_LineaEditable(acordesPorPosicion: {0: a}));
                    });
                  }
                },
                child: const Text('+ Línea de acordes')),
            TextButton(
                onPressed: () => _pegarLetra(s),
                child: const Text('Pegar letra'))
          ])
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final etiquetas = _etiquetas();
    final usados = _usados(_secciones);
    final sugerido = usados.length >= 8 ? sugerirTono(usados, _tono) : null;
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (salio, r) {
          if (!salio) _confirmarSalirSinGuardar();
        },
        child: Scaffold(
            appBar: AppBar(
                title: const FittedBox(child: Text('Letra y acordes')),
                actions: [
                  TextButton(onPressed: _confirmar, child: const Text('Listo'))
                ]),
            body: SafeArea(
                child: Column(children: [
              SegmentedButton<bool>(
                  style: SegmentedButton.styleFrom(
                      minimumSize: const Size(44, 36)),
                  segments: const [
                    ButtonSegment(value: false, label: Text('Editar')),
                    ButtonSegment(value: true, label: Text('Vista previa'))
                  ],
                  selected: {_previa},
                  onSelectionChanged: (v) => setState(() {
                        _cerrar();
                        _previa = v.first;
                      })),
              if (!_previa &&
                  sugerido != null &&
                  !_ignorados.contains(sugerido))
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              '¿La canción está en $sugerido? La mayoría de tus acordes son de $sugerido')),
                      TextButton(
                          onPressed: () => _cambiar(sugerido: sugerido),
                          child: const Text('Cambiar')),
                      TextButton(
                          onPressed: () =>
                              setState(() => _ignorados.add(sugerido)),
                          child: const Text('No'))
                    ])),
              Expanded(
                  child: _previa
                      ? SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: vistaPreviaAlabanza(_construir()))
                      : ReorderableListView(
                          padding: const EdgeInsets.all(12),
                          buildDefaultDragHandles: false,
                          onReorderItem: _reordenarSecciones,
                          footer: Punteado(TextButton(
                              onPressed: _agregarSeccion,
                              child: const Text('+ Agregar sección'))),
                          children: [
                              for (final (i, s) in _secciones.indexed)
                                Column(key: ObjectKey(s), children: [
                                  if (s.parte != null &&
                                      (i == 0 ||
                                          _secciones[i - 1].parte != s.parte))
                                    Row(children: [
                                      Expanded(
                                          child: Text(s.parte!,
                                              style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight:
                                                      FontWeight.w800))),
                                      IconButton(
                                          tooltip: 'Editar título',
                                          onPressed: () =>
                                              _pedirParte(i, editar: true),
                                          icon:
                                              const Icon(Icons.edit_outlined)),
                                      IconButton(
                                          tooltip: 'Quitar título',
                                          onPressed: () => _asignarParte(
                                              i,
                                              i == 0
                                                  ? null
                                                  : _secciones[i - 1].parte),
                                          icon: const Icon(
                                              Icons.remove_circle_outline))
                                    ]),
                                  _tarjeta(i, etiquetas[s]!)
                                ])
                            ])),
              if (_seleccion != null) _barra(usados)
            ]))));
  }
}

class _DialogoPegarLetra extends StatefulWidget {
  const _DialogoPegarLetra();

  @override
  State<_DialogoPegarLetra> createState() => _DialogoPegarLetraState();
}

class _DialogoPegarLetraState extends State<_DialogoPegarLetra> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirmar() {
    final lineas = _controller.text.split('\n');
    Navigator.of(context).pop(lineas);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      title: const EncabezadoDialogo('Pegar letra'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 8,
        minLines: 4,
        decoration: const InputDecoration(
          hintText: 'Pega o escribe varias líneas — cada renglón nuevo '
              'queda como una línea separada.',
          alignLabelWithHint: true,
        ),
      ),
      actions: [
        AccionesDialogo(
            textoSecundario: 'Cancelar',
            onSecundario: () => Navigator.of(context).pop(),
            textoPrimario: 'Agregar',
            onPrimario: _confirmar),
      ],
    );
  }
}

class _DialogoAcordeSuelto extends StatefulWidget {
  const _DialogoAcordeSuelto({this.valorInicial});

  final String? valorInicial;

  @override
  State<_DialogoAcordeSuelto> createState() => _DialogoAcordeSueltoState();
}

class _DialogoAcordeSueltoState extends State<_DialogoAcordeSuelto> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.valorInicial ?? '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? _error;
  void _aceptar() {
    final a = Acorde.parse(_controller.text);
    if (!a.reconocido ||
        RegExp(r'[\s\[\]]').hasMatch(_controller.text.trim())) {
      setState(() => _error = 'Revisa el acorde');
      return;
    }
    Navigator.pop(context, a.toString());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      title: const EncabezadoDialogo('Acorde'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.none,
        style: const TextStyle(fontSize: 16),
        decoration: InputDecoration(
          errorText: _error,
          labelText: 'Acorde',
          hintText: 'Ej. G, Em7, D/F#',
        ),
        onSubmitted: (_) => _aceptar(),
      ),
      actions: [
        AccionesDialogo(
            textoSecundario: 'Cancelar',
            onSecundario: () => Navigator.of(context).pop(),
            textoPrimario: 'Guardar',
            onPrimario: () => _aceptar()),
      ],
    );
  }
}

class _LineaEditable {
  _LineaEditable({String letra = '', Map<int, String>? acordesPorPosicion})
      : letraController = TextEditingController(text: letra),
        acordesPorPosicion = acordesPorPosicion ?? {};

  final TextEditingController letraController;
  final clave = GlobalKey();

  /// Los acordes largos pueden solaparse en una grilla de texto; en ese
  /// caso usamos los segmentos para conservar cada posición exacta.
  /// Mantiene las marcas de compás y repetición de progresiones importadas.
  bool get conCifrado =>
      acordesPorPosicion.isEmpty &&
      RegExp(r'\[[^\]]+\]').hasMatch(letraController.text);
  Iterable<String> get acordes => conCifrado
      ? construir()
          .segmentos
          .where((s) => s.acorde != null)
          .map((s) => s.acorde.toString())
      : acordesPorPosicion.values;

  LineaChordPro construir() {
    if (conCifrado) return ChordProParser.parseLinea(letraController.text);
    final letra = letraController.text;
    final entradas = acordesPorPosicion.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final fila = StringBuffer();
    for (final e in entradas) {
      if (fila.isNotEmpty && fila.length >= e.key) {
        int pos(int i) => i == entradas.length
            ? letra.length
            : entradas[i].key.clamp(0, letra.length);
        return LineaChordPro(segmentos: [
          if (pos(0) > 0) SegmentoChordPro(letra: letra.substring(0, pos(0))),
          for (final (i, e) in entradas.indexed)
            SegmentoChordPro(
                acorde: Acorde.parse(e.value),
                letra: letra.substring(pos(i), pos(i + 1)))
        ]);
      }
      while (fila.length < e.key) {
        fila.write(' ');
      }
      fila.write(e.value);
    }
    return EditorSimpleConversor.aLinea(fila.toString(), letra);
  }

  /// Posición de caracter dentro de `letraController.text` -> texto del
  /// acorde que va arriba de esa palabra. Se toca la palabra para
  /// editarlo desde la paleta.
  final Map<int, String> acordesPorPosicion;

  void dispose() {
    letraController.dispose();
  }
}

class _SeccionEditable {
  String? parte;
  _SeccionEditable({required this.tipo, this.parte})
      : lineas = [_LineaEditable()],
        tonoController = TextEditingController();

  _SeccionEditable._cargada(this.tipo, this.lineas, this.tonoController);

  factory _SeccionEditable.desde(SeccionChordPro seccion) {
    final tipo =
        seccion.tipo == TipoSeccion.otra ? TipoSeccion.verso : seccion.tipo;
    final lineas = seccion.lineas.map((linea) {
      if (linea.esProgresion) return _LineaEditable(letra: linea.toChordPro());
      final texto = EditorSimpleConversor.desdeLinea(linea);
      final posiciones = <int, String>{};
      var inicio = 0;
      for (final seg in linea.segmentos) {
        if (seg.acorde != null) {
          var pos = inicio;
          while (posiciones.containsKey(pos)) {
            pos++;
          }
          posiciones[pos] = seg.acorde.toString();
        }
        inicio += seg.letra.length;
      }
      return _LineaEditable(letra: texto.letra, acordesPorPosicion: posiciones);
    }).toList();
    if (lineas.isEmpty) lineas.add(_LineaEditable());
    final nombre = seccion.etiqueta.trim();
    return _SeccionEditable._cargada(
        tipo, lineas, TextEditingController(text: seccion.tonoBase ?? ''))
      ..parte = seccion.parte
      ..nombre = nombre.isEmpty ||
              nombre.replaceFirst(RegExp(r' \d+$'), '').toLowerCase() ==
                  _nombreTipo[tipo]!.toLowerCase()
          ? null
          : nombre;
  }
  String? nombre;

  /// Copia independiente de `original` — mismo tipo, tono, y cada línea
  /// con su propia letra y acordes (controllers nuevos, no compartidos).
  /// Usado por "Duplicar sección" para un coro/estribillo que se repite
  /// tal cual más adelante en la canción, sin tener que volver a
  /// escribirlo.
  factory _SeccionEditable.duplicadaDe(_SeccionEditable original) {
    final lineas = original.lineas
        .map((l) => _LineaEditable(
              letra: l.letraController.text,
              acordesPorPosicion: Map.of(l.acordesPorPosicion),
            ))
        .toList();
    return _SeccionEditable._cargada(
      original.tipo,
      lineas,
      TextEditingController(text: original.tonoController.text),
    )
      ..parte = original.parte
      ..nombre = original.nombre;
  }

  TipoSeccion tipo;
  final List<_LineaEditable> lineas;

  /// Tono de esta sección, solo si cambia respecto al de la canción — ver
  /// `SeccionChordPro.tonoBase`. Vacío en el caso normal.
  final TextEditingController tonoController;

  void dispose() {
    for (final l in lineas) {
      l.dispose();
    }
    tonoController.dispose();
  }
}
