import 'package:app_alabanzas/widgets/acciones_dialogo.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';
import 'package:flutter/material.dart';

import 'package:app_alabanzas/models/chordpro/chordpro_modelo.dart';
import 'package:app_alabanzas/services/chordpro/linea_editable.dart';
import '../../services/chordpro/acorde.dart';
import '../../services/chordpro/paleta_acordes.dart';
import '../../widgets/estilo/franja_ondas.dart';
import '../../widgets/estilo/tarjeta_flotante.dart';
import '../../widgets/linea_chordpro_widget.dart';
import 'pegar_letra.dart';
import 'controles_alabanza.dart';

import '../../core/theme/app_theme.dart';
import 'otro_acorde.dart';
part 'paso_acordes.dart';
part 'seccion_editable.dart';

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
      this.titulo = '',
      this.compas = '4/4',
      this.onTono});

  final String contenidoInicial, titulo, compas;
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
      final parseado = _fuente.cancion;
      for (final seccion in parseado.secciones) {
        _secciones.add(_SeccionEditable.desde(seccion));
      }
    }
    if (_secciones.isEmpty) {
      _secciones.add(_SeccionEditable(tipo: TipoSeccion.verso));
    }
    _inicial = _construir().toChordPro();
  }

  late final _fuente = FuenteEditor(widget.contenidoInicial);
  late final String _inicial;
  String get _salida => _construir().toChordPro() == _inicial
      ? widget.contenidoInicial
      : _fuente.guardar(_construir());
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

  int paso = 0;
  void ir(int i) {
    FocusScope.of(context).unfocus();
    setState(() => paso = i);
  }

  List<String> _usados(Iterable<_SeccionEditable> partes) => [
        for (final s in partes)
          for (final l in s.lineas)
            for (final seg in l.construir().segmentos)
              if (seg.acorde != null) seg.acorde.toString()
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
          for (final (i, l) in s.lineas.indexed) {
            s.lineas[i] = LineaEditable.desde(l.construir().transponer(n));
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
        if (parte.tipo == TipoSeccion.otra) {
          parte.tipo = TipoSeccion.verso;
          parte.nombre = null;
        }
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
          .where((l) => !l.soloAcordes || l.compases.isNotEmpty)
          .map((l) => l.construir())
          .toList();
      if (s.vacia) continue;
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
    Navigator.of(context).pop(_salida);
  }

  /// `PopScope` intercepta la flecha de atrás del AppBar (usa
  /// `Navigator.maybePop`) y el back del sistema — pero no los `pop()`
  /// directos como el de `_confirmar()` de arriba, así que tocar "Listo"
  /// sigue cerrando sin pasar por acá. Sin esto, perder lo que se
  /// escribió era con un solo toque de más: no había forma de volver
  /// atrás por error y darse cuenta.
  Future<void> _confirmarSalirSinGuardar() async {
    if (_tono == widget.tonoInicial && _salida == widget.contenidoInicial) {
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

  Future<void> _menu(_SeccionEditable s, String opcion) async {
    switch (opcion) {
      case 'Empieza una nueva canción del medley…':
        await _pedirParte(_secciones.indexOf(s));
      case 'Duplicar':
        _duplicarSeccion(s);
      case 'Subir':
        final i = _secciones.indexOf(s);
        _reordenarSecciones(i, i - 1);
      case 'Bajar':
        final i = _secciones.indexOf(s);
        _reordenarSecciones(i, i + 1);
      case 'Eliminar':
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
          setState(() {
            if (s.tipo == TipoSeccion.otra) {
              s.tipo = TipoSeccion.verso;
            }
            s.nombre = valor.isEmpty ? null : valor;
          });
        }
    }
  }

  Future<void> elegirTipo(_SeccionEditable s, String nombre) async {
    final tipo =
        _nombreTipo.keys.where((k) => _nombreTipo[k] == nombre).firstOrNull;
    final solo = tipo == null &&
        s.vacia &&
        await confirmar(context,
            titulo: '¿Solo acordes?',
            mensaje: 'Arma los compases en el paso Acordes.',
            textoConfirmar: 'Sí',
            textoCancelar: 'Con letra');
    if (!mounted) return;
    setState(() {
      s.tipo = tipo ?? TipoSeccion.verso;
      s.nombre = tipo == null ? nombre : null;
      if (solo) {
        s.lineas
          ..clear()
          ..add(LineaEditable.soloAcordes());
      } else if (s.instrumental) {
        s.lineas.add(LineaEditable());
      }
    });
  }

  Widget _tarjeta(int i, String etiqueta) {
    final s = _secciones[i];
    return TarjetaFlotante(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(etiqueta.isEmpty ? 'Letra' : etiqueta,
                    style: Theme.of(context).textTheme.titleMedium)),
            if (s.tonoController.text.isNotEmpty)
              InputChip(
                  label: Text(s.tonoController.text),
                  onDeleted: () => setState(s.tonoController.clear)),
            PopupMenuButton<String>(
                onSelected: (v) => _menu(s, v),
                itemBuilder: (_) => [
                      for (final v in [
                        'Empieza una nueva canción del medley…',
                        'Duplicar',
                        'Esta parte cambia de tono…',
                        'Renombrar',
                        if (i > 0) 'Subir',
                        if (i + 1 < _secciones.length) 'Bajar',
                        if (_secciones.length > 1) 'Eliminar'
                      ])
                        PopupMenuItem(value: v, child: Text(v))
                    ])
          ]),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final t in [
                  'Intro',
                  'Verso',
                  'Pre-coro',
                  'Coro',
                  'Puente',
                  'Interludio',
                  'Final',
                  'Tag'
                ])
                  ficha(
                      t,
                      (['Intro', 'Interludio', 'Final'].contains(s.nombre)
                              ? s.nombre
                              : _nombreTipo[s.tipo]) ==
                          t,
                      () => elegirTipo(s, t))
              ])),
          if (s.instrumental)
            TextButton.icon(
                icon: const Icon(Icons.music_note),
                onPressed: () => ir(1),
                label: const Text('Solo acordes · Editar compases'))
          else
            TextFormField(
                key: ObjectKey(s.lineas),
                initialValue: s.texto,
                onChanged: s.escribir,
                minLines: 3,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                    hintText: 'Escribe la letra aquí',
                    border: InputBorder.none)),
        ]));
  }

  bool musico = true;
  Future<void> pegar() async {
    final Pegado? resultado = await Navigator.push<Pegado>(
        context,
        MediaQuery.disableAnimationsOf(context)
            ? PageRouteBuilder<Pegado>(
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
                pageBuilder: (_, a, b) => PegarLetra(_tono))
            : MaterialPageRoute<Pegado>(
                fullscreenDialog: true, builder: (_) => PegarLetra(_tono)));
    if (!mounted || resultado == null) return;
    setState(() {
      if (_secciones.last.vacia) {
        _secciones.removeLast().dispose();
      }
      _secciones
          .addAll(resultado.cancion.secciones.map(_SeccionEditable.desde));
      _tono = resultado.tono ?? _tono;
    });
  }

  Widget previa() => Column(children: [
        Wrap(children: [
          for (final m in [true, false])
            ficha(m ? 'Músico' : 'Cantante', m == musico,
                () => setState(() => musico = m))
        ]),
        Expanded(
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: PreviaEditor(_construir(), musico: musico))),
        Row(children: [
          Expanded(
              child: TextButton(
                  onPressed: () => ir(1), child: const Text('← Acordes'))),
          Expanded(
              child: FilledButton(
                  onPressed: _confirmar, child: const Text('Guardar letra')))
        ])
      ]);
  Widget _letra() {
    final etiquetas = _etiquetas();
    return SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          for (final (i, s) in _secciones.indexed)
            Column(key: ObjectKey(s), children: [
              if (s.parte != null &&
                  (i == 0 || _secciones[i - 1].parte != s.parte))
                Row(children: [
                  Expanded(
                      child: Text(s.parte!,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800))),
                  IconButton(
                      tooltip: 'Editar título',
                      onPressed: () => _pedirParte(i, editar: true),
                      icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                      tooltip: 'Quitar título',
                      onPressed: () => _asignarParte(
                          i, i == 0 ? null : _secciones[i - 1].parte),
                      icon: const Icon(Icons.remove_circle_outline))
                ]),
              _tarjeta(i, etiquetas[s]!)
            ]),
          Wrap(children: [
            TextButton(
                onPressed: _agregarSeccion, child: const Text('+ Sección')),
            TextButton(onPressed: pegar, child: const Text('Pegar canción'))
          ])
        ]));
  }

  @override
  Widget build(BuildContext context) {
    const pasos = ['Letra', 'Acordes', 'Vista previa'];
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (salio, r) {
          if (!salio) _confirmarSalirSinGuardar();
        },
        child: Scaffold(
            body: Column(children: [
          FranjaOndas(
              alto: 118 + MediaQuery.paddingOf(context).top,
              radioInferior: 24,
              animar: false,
              child: Column(children: [
                Row(children: [
                  BackButton(
                      color: Colors.white,
                      onPressed: _confirmarSalirSinGuardar),
                  Expanded(
                      child: Text(
                          widget.titulo.isEmpty
                              ? 'Letra y acordes'
                              : widget.titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white))),
                  TextButton(
                      onPressed: _confirmar,
                      child: const Text('Listo',
                          style: TextStyle(color: Colors.white)))
                ]),
                Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      for (final (i, t) in pasos.indexed)
                        Expanded(
                            child: GestureDetector(
                                onTap: () => ir(i),
                                child: Container(
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: i == paso
                                            ? Colors.white
                                            : Colors.white.withValues(
                                                alpha: i < paso ? 0.2 : 0),
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    child: FittedBox(
                                        child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                          if (i < paso)
                                            const Icon(Icons.check,
                                                size: 16, color: Colors.white),
                                          Text(t,
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: i == paso
                                                      ? const Color(0xff1f55d0)
                                                      : i < paso
                                                          ? Colors.white
                                                          : FranjaOndas
                                                              .textoSecundario))
                                        ])))))
                    ]))
              ])),
          Expanded(
              child: SafeArea(
                  top: false,
                  child: Column(children: [
                    Expanded(
                        child: switch (paso) {
                      0 => _letra(),
                      1 => _PasoAcordes(this),
                      _ => previa()
                    }),
                    if (paso == 0)
                      Padding(
                          padding: const EdgeInsets.all(10),
                          child: FilledButton(
                              onPressed: () => ir(1),
                              child: const Text('Siguiente: poner acordes →')))
                  ])))
        ])));
  }
}
