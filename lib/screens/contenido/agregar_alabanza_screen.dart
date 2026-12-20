import 'detalle_alabanza_screen.dart';
import 'package:app_alabanzas/widgets/toast_unisono.dart';
import 'package:app_alabanzas/widgets/error_campo.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/genero_colores.dart';
import 'package:app_alabanzas/models/artista.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/ritmo.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/screens/contenido/detectar_tonalidad_screen.dart';
import 'package:app_alabanzas/screens/contenido/editor_chordpro_screen.dart';
import 'package:app_alabanzas/screens/contenido/editor_simple_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/importar_lacuerda_service.dart';
import 'package:app_alabanzas/widgets/dialogo_importar_url.dart';
import 'package:app_alabanzas/widgets/dialogo_nuevo_genero.dart';
import '../../services/chordpro/paleta_acordes.dart';
import '../../services/chordpro/chordpro_parser.dart';
import '../../core/theme/app_theme.dart';
import 'controles_alabanza.dart';

enum ModoAlta { lacuerda, chordPro, cero }

/// Géneros con los que arranca la colección `ritmos` la primera vez que se
/// abre este formulario y todavía está vacía — típicos de un repertorio de
/// alabanza latinoamericano. El líder no está atado a esta lista: son solo
/// los datos iniciales de una colección de Firestore común, así que sumar
/// un género nuevo es tan simple como escribirlo (ver `_agregarGenero`).
const _generosPorDefecto = [
  'Adoración',
  'Júbilo',
  'Cumbia',
  'Coritos',
  'Balada',
  'Salsa',
  'Merengue',
  'Rock cristiano',
  'Instrumental',
];

class AgregarAlabanzaScreen extends StatefulWidget {
  const AgregarAlabanzaScreen(
      {super.key, this.cancionExistente, this.modoInicial = ModoAlta.cero});
  final ModoAlta modoInicial;

  final Cancion? cancionExistente;

  @override
  State<AgregarAlabanzaScreen> createState() => _AgregarAlabanzaScreenState();
}

class _AgregarAlabanzaScreenState extends State<AgregarAlabanzaScreen> {
  final _focoLetra = FocusNode();
  bool _tituloTocado = false;
  bool _faltaLetra = false;
  late final _tituloController =
      ControlCampo(text: widget.cancionExistente?.titulo ?? '');
  final _artistaController = TextEditingController();
  late final _bpmController = TextEditingController(
    text: widget.cancionExistente?.bpm?.toString() ?? '',
  );
  late final _compasController =
      TextEditingController(text: widget.cancionExistente?.compas ?? '');
  final _etiquetaController = TextEditingController();

  late String _tono = widget.cancionExistente?.tonoOriginal ?? 'C';
  late String _contenidoChordPro =
      widget.cancionExistente?.contenidoChordPro ?? '';
  late final List<String> _etiquetas = [...?widget.cancionExistente?.etiquetas];
  late String? _ritmoId = widget.cancionExistente?.ritmoId;
  bool _guardando = false;
  bool _esLider = false;
  bool _importando = false;

  bool get _editando => widget.cancionExistente != null;

  @override
  void initState() {
    super.initState();
    _sembrarGenerosPorDefecto();
    _cargarEsLider();
    final artistaId = widget.cancionExistente?.artistaId;
    if (artistaId != null) _cargarNombreArtista(artistaId);
  }

  Future<void> _cargarEsLider() async {
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    if (uid == null) return;
    final miembro = await context.read<MiembroRepository>().buscarPorUid(uid);
    if (!mounted) return;
    setState(
        () => _esLider = miembro?.roles.contains(RolMiembro.lider) ?? false);
    if (!_editando && widget.modoInicial != ModoAlta.cero) {
      _iniciar(widget.modoInicial);
    }
  }

  /// Issue #26 — solo el líder ve el botón; igual queda cubierto del lado
  /// del servidor (la Cloud Function rechaza a quien no sea líder), así
  /// que esto es solo para no mostrar algo que va a fallar.
  Future<void> _importarDesdeLacuerda() async {
    final url = await showDialog<String>(
      context: context,
      builder: (_) => const DialogoImportarUrl(),
    );
    if (url == null || url.trim().isEmpty || !mounted) return;
    await _importarUrl(url);
  }

  Future<void> _importarUrl(String url) async {
    if (_importando) return;
    setState(() => _importando = true);
    try {
      final importada =
          await ImportarLacuerdaService().importarDesdeUrl(url.trim());
      if (!mounted) return;
      setState(() {
        _tituloController.text = importada.titulo;
        _artistaController.text = importada.artista;
        _contenidoChordPro = importada.contenidoChordPro;
        if (importada.tono != null && importada.tono!.isNotEmpty) {
          _tono = importada.tono!;
        }
      });
      mostrarToast(
          context, 'Importado — revisa título, tono y letra antes de guardar');
    } on ImportarLacuerdaExcepcion catch (e) {
      if (!mounted) return;
      mostrarToast(context, e.mensaje,
          tipo: TipoToast.error, textoAccion: 'Reintentar', onAccion: () {
        if (mounted) _importarUrl(url);
      });
    } finally {
      if (mounted) setState(() => _importando = false);
    }
  }

  Future<void> _cargarNombreArtista(String artistaId) async {
    final artista =
        await context.read<Repositorio<Artista>>().fetchById(artistaId);
    if (!mounted || artista == null) return;
    _artistaController.text = artista.nombre;
  }

  Future<void> _sembrarGenerosPorDefecto() async {
    final repositorio = context.read<Repositorio<Ritmo>>();
    final existentes = await repositorio.fetchAll();
    if (existentes.isNotEmpty) return;
    for (final nombre in _generosPorDefecto) {
      await repositorio.crear(Ritmo(id: '', nombre: nombre));
    }
  }

  @override
  void dispose() {
    _focoLetra.dispose();
    _tituloController.dispose();
    _artistaController.dispose();
    _bpmController.dispose();
    _compasController.dispose();
    _etiquetaController.dispose();
    super.dispose();
  }

  void _agregarEtiqueta() {
    final valor = _etiquetaController.text.trim();
    if (valor.isEmpty || _etiquetas.contains(valor)) return;
    setState(() {
      _etiquetas.add(valor);
      _etiquetaController.clear();
    });
  }

  ModoAlta _modo = ModoAlta.cero;
  Future<void> _iniciar(ModoAlta modo) async {
    if (modo == ModoAlta.lacuerda && !_esLider) {
      mostrarToast(context, 'Solo el líder puede importar desde LaCuerda.');
      return;
    }
    setState(() => _modo = modo);
    if (modo == ModoAlta.lacuerda) await _importarDesdeLacuerda();
    if (modo == ModoAlta.chordPro) await _abrirEditorChordPro();
  }

  Future<void> _tonoNuevo([String? elegido]) async {
    final hay = ChordProParser.parse(_contenidoChordPro).secciones.any(
        (s) => s.lineas.any((l) => l.segmentos.any((a) => a.acorde != null)));
    final cambio = await elegirCambio(context, _tono, hay, elegido: elegido);
    if (!mounted || cambio == null) return;
    setState(() {
      _contenidoChordPro = cambiarTono(_contenidoChordPro, _tono, cambio.tono,
          transponer: cambio.transponer);
      _tono = cambio.tono;
    });
  }

  Future<void> _elegirTono() async {
    final elegido = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => DetectarTonalidadScreen(
            tonoSugerido: detectarTono(ChordProParser.parse(_contenidoChordPro)
                    .secciones
                    .expand((s) => s.lineas)
                    .expand((l) => l.segmentos)
                    .where((s) => s.acorde != null)
                    .map((s) => s.acorde.toString())) ??
                _tono),
      ),
    );
    if (mounted && elegido != null) await _tonoNuevo(elegido);
  }

  /// Camino principal: acordes arriba, letra abajo, sin sintaxis que
  /// aprender. Es lo que ve cualquiera que toque "Letra y acordes".
  Future<void> _abrirEditorSimple() async {
    final resultado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditorSimpleScreen(
            titulo: _tituloController.text.trim(),
            compas: _compasController.text.trim().isEmpty
                ? '4/4'
                : _compasController.text.trim(),
            tonoInicial: _tono,
            onTono: (t) => _tono = t,
            contenidoInicial: _contenidoChordPro),
      ),
    );
    if (!mounted || resultado == null) return;
    setState(() {
      _contenidoChordPro = resultado;
      _faltaLetra = resultado.trim().isEmpty;
    });
    if (resultado.trim().isEmpty) return;
    // El editor en sí no guarda nada en Firestore todavía (eso pasa recién
    // al tocar "Guardar alabanza" más abajo) — este aviso es para que
    // quede claro que la letra SÍ quedó cargada en el formulario, aunque
    // la canción en conjunto todavía no se haya guardado.
    mostrarToast(
        context, 'Letra y acordes cargados — falta guardar la alabanza');
  }

  /// Camino secundario, para quien ya tiene el archivo ChordPro de otra
  /// app/iglesia y lo quiere pegar tal cual — ver README, "Cargar tu
  /// propio repertorio".
  Future<void> _abrirEditorChordPro() async {
    final resultado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            EditorChordProScreen(contenidoInicial: _contenidoChordPro),
      ),
    );
    if (mounted && resultado != null) {
      setState(() {
        _contenidoChordPro = resultado;
        _faltaLetra = resultado.trim().isEmpty;
      });
    }
  }

  /// Reutiliza un `Artista` existente por nombre (sin distinguir
  /// mayúsculas) o crea uno nuevo — el formulario pide el nombre en texto
  /// libre, no un picker, así que resolvemos la referencia acá.
  Future<String?> _resolverArtista(Repositorio<Artista> repositorio) async {
    final nombre = _artistaController.text.trim();
    if (nombre.isEmpty) return null;
    final existentes = await repositorio.fetchAll();
    for (final artista in existentes) {
      if (artista.nombre.toLowerCase() == nombre.toLowerCase()) {
        return artista.id;
      }
    }
    return repositorio.crear(Artista(id: '', nombre: nombre));
  }

  /// Alta rápida de un género que no está en la lista — un diálogo chico
  /// para una sola decisión puntual, no un formulario propio (a diferencia
  /// de Editar perfil, que si es un dato central de cuenta).
  Future<void> _agregarGenero(Repositorio<Ritmo> repositorio) async {
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => const DialogoNuevoGenero(),
    );
    if (nombre == null || nombre.isEmpty || !mounted) return;
    // Mismo criterio que `_resolverArtista`: sin distinguir mayúsculas, para
    // no terminar con "Adoración" y "adoración" como dos géneros separados.
    final existentes = await repositorio.fetchAll();
    for (final ritmo in existentes) {
      if (ritmo.nombre.toLowerCase() == nombre.toLowerCase()) {
        if (!mounted) return;
        setState(() => _ritmoId = ritmo.id);
        mostrarToast(
            context, 'Ya existía el género "${ritmo.nombre}" — se usó ese');
        return;
      }
    }
    final id = await repositorio.crear(Ritmo(id: '', nombre: nombre));
    if (!mounted) return;
    setState(() => _ritmoId = id);
  }

  Future<void> _guardar() async {
    if (_tituloController.text.trim().isEmpty) {
      _tituloController.marcar('Falta el título', () => setState(() {}));
      return;
    }
    if (_contenidoChordPro.trim().isEmpty) {
      setState(() => _faltaLetra = true);
      enfocarError(_focoLetra);
      return;
    }
    _agregarEtiqueta();
    setState(() => _guardando = true);

    final artistaRepositorio = context.read<Repositorio<Artista>>();
    final cancionRepositorio = context.read<Repositorio<Cancion>>();

    try {
      final artistaId = await _resolverArtista(artistaRepositorio);
      final cancion = Cancion(
        id: widget.cancionExistente?.id ?? '',
        titulo: _tituloController.text.trim(),
        ritmoId: _ritmoId,
        artistaId: artistaId,
        tonoOriginal: _tono,
        contenidoChordPro: _contenidoChordPro,
        bpm: int.tryParse(_bpmController.text.trim()),
        compas: _compasController.text.trim().isEmpty
            ? null
            : _compasController.text.trim(),
        etiquetas: _etiquetas,
        creadaEn: widget.cancionExistente?.creadaEn ?? DateTime.now(),
      );
      var idGuardado = cancion.id;
      if (_editando) {
        await cancionRepositorio.actualizar(cancion.id, cancion);
      } else {
        idGuardado = await cancionRepositorio.crear(cancion);
      }

      if (!mounted) return;
      final navegador = Navigator.of(context);
      navegador.pop();
      mostrarToast(
          context, _editando ? 'Cambios guardados' : 'Canción guardada',
          tipo: TipoToast.exito, textoAccion: 'Ver', onAccion: () {
        if (!navegador.mounted) return;
        navegador.push(MaterialPageRoute(
            builder: (_) => DetalleAlabanzaScreen(cancionId: idGuardado)));
      });
    } catch (_) {
      // Sin esto, si falla la lectura/escritura (ej. sin internet y sin
      // caché todavía para este equipo), la pantalla se quedaba con el
      // spinner trabado para siempre y sin ningún aviso — ver reporte de
      // la prueba en vivo del 2026-11-28.
      if (!mounted) return;
      mostrarToast(
          context, 'No se pudo guardar — revisa tu conexión e intenta de nuevo',
          tipo: TipoToast.error, textoAccion: 'Reintentar', onAccion: () {
        if (mounted) _guardar();
      });
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  /// true si hay algo escrito que se perdería al salir sin tocar
  /// "Guardar" — comparado contra lo que ya traía `cancionExistente` (al
  /// editar) o contra "vacío" (al crear). Antes de esto, la flecha de
  /// atrás o el botón físico del celular cerraban el formulario sin
  /// avisar nada, sin importar cuánto se hubiera escrito.
  bool get _hayCambiosSinGuardar {
    final original = widget.cancionExistente;
    if (_tono != (original?.tonoOriginal ?? 'C')) return true;
    if (original == null) {
      return _tituloController.text.trim().isNotEmpty ||
          _contenidoChordPro.trim().isNotEmpty;
    }
    return _tituloController.text.trim() != original.titulo ||
        _contenidoChordPro != original.contenidoChordPro;
  }

  Future<void> _confirmarSalirSinGuardar() async {
    if (!_hayCambiosSinGuardar) {
      Navigator.of(context).pop();
      return;
    }
    final descartar = await confirmar(context,
        titulo:
            _editando ? '¿Descartar los cambios?' : '¿Descartar esta alabanza?',
        mensaje: _editando
            ? 'Los cambios que hiciste no se guardaron. No se puede deshacer.'
            : 'Se perderá lo que cargaste (título, letra y acordes). No se puede deshacer.',
        textoCancelar: 'Seguir editando',
        textoConfirmar: 'Descartar',
        tipo: TipoDialogo.destructivo);
    if (descartar && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context), c = tema.colorScheme;
    final letra = _contenidoChordPro.trim().isNotEmpty;
    final guardar = !_guardando &&
            !_importando &&
            letra &&
            _tituloController.text.trim().isNotEmpty
        ? _guardar
        : null;
    Widget etiqueta(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(t,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)));
    InputDecoration caja([String? pista]) => InputDecoration(
        filled: true,
        fillColor: c.surfaceContainer,
        hintText: pista,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none));
    Widget opcion(ModoAlta modo, IconData icono, String nombre, String pista) {
      final activo = _modo == modo;
      return Expanded(
          child: InkWell(
              onTap: _importando ? null : () => _iniciar(modo),
              child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color:
                          activo ? c.primary.withValues(alpha: .09) : c.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          width: activo ? 2 : 1,
                          color: activo ? c.primary : c.outlineVariant)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icono, color: c.primary),
                        const SizedBox(height: 6),
                        Text(nombre,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Text(pista,
                            style: TextStyle(
                                fontSize: 11, color: c.onSurfaceVariant))
                      ]))));
    }

    Widget dato(String nombre, Widget campo, {int flex = 10}) => Expanded(
        flex: flex,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [etiqueta(nombre), SizedBox(height: 48, child: campo)]));
    final repo = context.read<Repositorio<Ritmo>>();
    final previa = ChordProParser.parse(_contenidoChordPro);
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (salio, resultado) {
          if (!salio) _confirmarSalirSinGuardar();
        },
        child: Scaffold(
            appBar: AppBar(
                titleSpacing: 0,
                leading: CloseButton(onPressed: _confirmarSalirSinGuardar),
                title: FittedBox(
                    child: Text(
                        _editando ? 'Editar alabanza' : 'Nueva alabanza',
                        style: tema.textTheme.titleLarge?.copyWith(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: c.onSurface))),
                actions: [
                  TextButton(onPressed: guardar, child: const Text('Guardar'))
                ]),
            body: SafeArea(
                child: Column(children: [
              Expanded(
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      children: [
                    if (!_editando) ...[
                      etiqueta('¿Cómo quieres empezar?'),
                      IntrinsicHeight(
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                            opcion(ModoAlta.lacuerda, Icons.link,
                                'Desde LaCuerda', 'Pega el enlace'),
                            const SizedBox(width: 6),
                            opcion(
                                ModoAlta.chordPro,
                                Icons.description_outlined,
                                'Editor avanzado',
                                'Archivo .cho'),
                            const SizedBox(width: 6),
                            opcion(ModoAlta.cero, Icons.edit_outlined,
                                'Desde cero', 'Escribe tú')
                          ])),
                      if (_importando) const LinearProgressIndicator()
                    ],
                    etiqueta('Título *'),
                    TextField(
                        controller: _tituloController,
                        focusNode: _tituloController.foco,
                        onChanged: (valor) => setState(() {
                              _tituloTocado = true;
                            }),
                        decoration: _tituloController.decorar(caja().copyWith(
                            errorText: _tituloTocado &&
                                    _tituloController.text.trim().isEmpty
                                ? 'Falta el título'
                                : null))),
                    etiqueta('Artista o ministerio'),
                    TextField(
                        controller: _artistaController,
                        decoration: caja('Ej. Miel San Marcos')),
                    etiqueta('Música'),
                    Text(
                        '${nombreTono(_tono)}${_tono.endsWith("m") ? " · relativo de ${relativo(_tono)}" : ""}'),
                    Wrap(children: [
                      for (final m in [false, true])
                        ficha(m ? 'Menor' : 'Mayor', _tono.endsWith('m') == m,
                            () {
                          if (_tono.endsWith('m') != m) {
                            _tonoNuevo(relativo(_tono));
                          }
                        }),
                      TextButton(
                          onPressed: () => _tonoNuevo(),
                          child: const Text('Ver todos'))
                    ]),
                    Wrap(children: [
                      for (final t in (_tono.endsWith('m')
                          ? ['Am', 'Em', 'Dm', 'Bm', 'F#m']
                          : ['C', 'G', 'D', 'A', 'F']))
                        ficha(t, t == _tono, () => _tonoNuevo(t))
                    ]),
                    Row(children: [
                      dato(
                          'Tono',
                          InkWell(
                              onTap: () => _tonoNuevo(),
                              child: InputDecorator(
                                  decoration: caja(),
                                  child: Row(children: [
                                    Expanded(
                                        child: Text(_tono,
                                            style: TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.colorAcorde(
                                                    tema.brightness)))),
                                    const Icon(Icons.expand_more, size: 18)
                                  ]))),
                          flex: 12),
                      const SizedBox(width: 8),
                      dato(
                          'BPM',
                          TextField(
                              controller: _bpmController,
                              keyboardType: TextInputType.number,
                              decoration: caja())),
                      const SizedBox(width: 8),
                      dato(
                          'Compás',
                          TextField(
                              controller: _compasController,
                              decoration: caja('4/4')))
                    ]),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                            onPressed: _elegirTono,
                            child:
                                const Text('¿No sabes el tono? Detectarlo'))),
                    etiqueta('Género'),
                    StreamBuilder<List<Ritmo>>(
                        stream: repo.watchAll(),
                        builder: (context, snapshot) {
                          final generos = [...?snapshot.data]
                            ..sort((a, b) => a.nombre.compareTo(b.nombre));
                          return Wrap(children: [
                            for (final g in generos)
                              ficha(
                                  g.nombre,
                                  _ritmoId == g.id,
                                  () => setState(() => _ritmoId =
                                      _ritmoId == g.id ? null : g.id),
                                  punto: colorDeGenero(generos, g.id),
                                  suave: true),
                            ficha('+ Nuevo', false, () => _agregarGenero(repo))
                          ]);
                        }),
                    etiqueta('Etiquetas'),
                    InputDecorator(
                        decoration: caja(),
                        child: Wrap(spacing: 6, children: [
                          for (final e in _etiquetas)
                            InputChip(
                                label: Text(e),
                                onDeleted: () =>
                                    setState(() => _etiquetas.remove(e))),
                          SizedBox(
                              width: 175,
                              child: TextField(
                                  controller: _etiquetaController,
                                  onSubmitted: (_) => _agregarEtiqueta(),
                                  decoration: const InputDecoration.collapsed(
                                      hintText: 'Agregar etiqueta…')))
                        ])),
                    etiqueta('Letra y acordes *'),
                    Focus(
                        focusNode: _focoLetra,
                        child: Punteado(Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(children: [
                              if (!letra) ...[
                                const Text('Todavía no hay letra',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const Text(
                                    'Escribe la letra y toca cada palabra para ponerle su acorde.',
                                    textAlign: TextAlign.center)
                              ] else ...[
                                vistaPreviaAlabanza(previa, limite: 2),
                                if (previa.secciones.length > 2)
                                  Opacity(
                                      opacity: .6,
                                      child: TextButton(
                                          onPressed: _abrirEditorSimple,
                                          child: const Text('Ver más')))
                              ],
                              if (_faltaLetra && !letra)
                                Text('Falta la letra',
                                    style: TextStyle(color: c.error)),
                              FilledButton.tonal(
                                  onPressed: _abrirEditorSimple,
                                  child: Text(letra
                                      ? 'Editar letra y acordes'
                                      : 'Escribir letra y acordes'))
                            ])))),
                    if (_editando)
                      TextButton(
                          onPressed: _abrirEditorChordPro,
                          child: const Text('Editor avanzado'))
                  ])),
              Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                            style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12))),
                            onPressed: guardar,
                            child: const Text('Guardar alabanza'))),
                    const SizedBox(height: 4),
                    Text('Queda disponible sin internet en tu equipo.',
                        style:
                            TextStyle(fontSize: 12, color: c.onSurfaceVariant))
                  ]))
            ]))));
  }
}
