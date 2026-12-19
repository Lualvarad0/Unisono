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
import 'package:app_alabanzas/widgets/chip_genero.dart';
import 'package:app_alabanzas/widgets/dialogo_importar_url.dart';
import 'package:app_alabanzas/widgets/dialogo_nuevo_genero.dart';
import 'package:app_alabanzas/widgets/encabezado_seccion.dart';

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

/// Pantalla 9: cargar una alabanza — nueva o, si se pasa
/// [cancionExistente], editar una que ya está en el repertorio (mismo
/// patrón que `AgregarActividadScreen` con `actividadExistente`). Sigue
/// el flujo sugerido del diseño (Agregar → Editor → Detectar tono →
/// Guardar), pero como pantalla única con secciones en vez de wizard de
/// varios pasos — con solo 5 campos + el editor no hace falta partirlo
/// en pantallas propias.
class AgregarAlabanzaScreen extends StatefulWidget {
  const AgregarAlabanzaScreen({super.key, this.cancionExistente});

  final Cancion? cancionExistente;

  @override
  State<AgregarAlabanzaScreen> createState() => _AgregarAlabanzaScreenState();
}

class _AgregarAlabanzaScreenState extends State<AgregarAlabanzaScreen> {
  final _focoLetra = FocusNode();
  bool _faltaLetra = false;
  late final _tituloController = ControlCampo(text: widget.cancionExistente?.titulo ?? '');
  final _artistaController = TextEditingController();
  late final _bpmController = TextEditingController(
    text: widget.cancionExistente?.bpm?.toString() ?? '',
  );
  late final _compasController = TextEditingController(text: widget.cancionExistente?.compas ?? '');
  final _etiquetaController = TextEditingController();

  late String _tono = widget.cancionExistente?.tonoOriginal ?? 'C';
  late String _contenidoChordPro = widget.cancionExistente?.contenidoChordPro ?? '';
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
    setState(() => _esLider = miembro?.roles.contains(RolMiembro.lider) ?? false);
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
      final importada = await ImportarLacuerdaService().importarDesdeUrl(url.trim());
      if (!mounted) return;
      setState(() {
        _tituloController.text = importada.titulo;
        _artistaController.text = importada.artista;
        _contenidoChordPro = importada.contenidoChordPro;
        if (importada.tono != null && importada.tono!.isNotEmpty) {
          _tono = importada.tono!;
        }
      });
      mostrarToast(context, 'Importado — revisa título, tono y letra antes de guardar');
    } on ImportarLacuerdaExcepcion catch (e) {
      if (!mounted) return;
      mostrarToast(context, e.mensaje, tipo: TipoToast.error, textoAccion: 'Reintentar',
          onAccion: () {
        if (mounted) _importarUrl(url);
      });
    } finally {
      if (mounted) setState(() => _importando = false);
    }
  }

  Future<void> _cargarNombreArtista(String artistaId) async {
    final artista = await context.read<Repositorio<Artista>>().fetchById(artistaId);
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

  Future<void> _elegirTono() async {
    final elegido = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => DetectarTonalidadScreen(tonoSugerido: _tono),
      ),
    );
    if (elegido != null) setState(() => _tono = elegido);
  }

  /// Camino principal: acordes arriba, letra abajo, sin sintaxis que
  /// aprender. Es lo que ve cualquiera que toque "Letra y acordes".
  Future<void> _abrirEditorSimple() async {
    final resultado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditorSimpleScreen(contenidoInicial: _contenidoChordPro),
      ),
    );
    if (resultado == null) return;
    setState(() => _contenidoChordPro = resultado);
    if (!mounted) return;
    // El editor en sí no guarda nada en Firestore todavía (eso pasa recién
    // al tocar "Guardar alabanza" más abajo) — este aviso es para que
    // quede claro que la letra SÍ quedó cargada en el formulario, aunque
    // la canción en conjunto todavía no se haya guardado.
    mostrarToast(context, 'Letra y acordes cargados — falta guardar la alabanza');
  }

  /// Camino secundario, para quien ya tiene el archivo ChordPro de otra
  /// app/iglesia y lo quiere pegar tal cual — ver README, "Cargar tu
  /// propio repertorio".
  Future<void> _abrirEditorChordPro() async {
    final resultado = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EditorChordProScreen(contenidoInicial: _contenidoChordPro),
      ),
    );
    if (resultado != null) setState(() => _contenidoChordPro = resultado);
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
        mostrarToast(context, 'Ya existía el género "${ritmo.nombre}" — se usó ese');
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
        compas: _compasController.text.trim().isEmpty ? null : _compasController.text.trim(),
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
      mostrarToast(context, _editando ? 'Cambios guardados' : 'Canción guardada',
          tipo: TipoToast.exito, textoAccion: 'Ver', onAccion: () {
        if (!navegador.mounted) return;
        navegador
            .push(MaterialPageRoute(builder: (_) => DetalleAlabanzaScreen(cancionId: idGuardado)));
      });
    } catch (_) {
      // Sin esto, si falla la lectura/escritura (ej. sin internet y sin
      // caché todavía para este equipo), la pantalla se quedaba con el
      // spinner trabado para siempre y sin ningún aviso — ver reporte de
      // la prueba en vivo del 2026-11-28.
      if (!mounted) return;
      mostrarToast(context, 'No se pudo guardar — revisa tu conexión e intenta de nuevo',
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
    if (original == null) {
      return _tituloController.text.trim().isNotEmpty || _contenidoChordPro.trim().isNotEmpty;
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
        titulo: _editando ? '¿Descartar los cambios?' : '¿Descartar esta alabanza?',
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
    final tema = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _confirmarSalirSinGuardar();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editando ? 'Editar alabanza' : 'Nueva alabanza'),
        ),
        body: Form(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const EncabezadoSeccion('DATOS BÁSICOS'),
              const SizedBox(height: 12),
              TextFormField(
                focusNode: _tituloController.foco,
                controller: _tituloController,
                decoration: _tituloController.decorar(const InputDecoration(labelText: 'Título *')),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _artistaController,
                decoration: const InputDecoration(labelText: 'Artista / Ministerio'),
              ),
              if (_esLider) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _importando ? null : _importarDesdeLacuerda,
                    icon: _importando
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Importar desde lacuerda.net'),
                  ),
                ),
              ],
              const SizedBox(height: 28),
              const EncabezadoSeccion('DETALLES MUSICALES'),
              const SizedBox(height: 12),
              InkWell(
                onTap: _elegirTono,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Tono original'),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_tono, style: tema.textTheme.bodyLarge),
                      // chevron_right (no expand_more) a propósito: este
                      // campo no despliega un menú acá mismo, navega a
                      // DetectarTonalidadScreen — el ícono tiene que avisar
                      // eso, no parecer un dropdown que no es.
                      Icon(
                        Icons.chevron_right,
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _bpmController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'BPM'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _compasController,
                      decoration: const InputDecoration(
                        labelText: 'Compás',
                        hintText: '4/4',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Género', style: tema.textTheme.labelLarge),
              const SizedBox(height: 8),
              StreamBuilder<List<Ritmo>>(
                stream: context.read<Repositorio<Ritmo>>().watchAll(),
                builder: (context, snapshot) {
                  final generos = [...snapshot.data ?? const <Ritmo>[]]
                    ..sort((a, b) => a.nombre.compareTo(b.nombre));
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final genero in generos)
                        ChipGenero(
                          nombre: genero.nombre,
                          color: colorDeGenero(generos, genero.id),
                          seleccionado: _ritmoId == genero.id,
                          onTap: () => setState(
                            () => _ritmoId = _ritmoId == genero.id ? null : genero.id,
                          ),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: const Text('Nuevo'),
                        onPressed: () => _agregarGenero(
                          context.read<Repositorio<Ritmo>>(),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              const EncabezadoSeccion('ETIQUETAS'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final etiqueta in _etiquetas)
                    Chip(
                      label: Text(etiqueta),
                      onDeleted: () => setState(() => _etiquetas.remove(etiqueta)),
                    ),
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: _etiquetaController,
                      decoration: const InputDecoration(hintText: '+ etiqueta'),
                      onSubmitted: (_) => _agregarEtiqueta(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const EncabezadoSeccion('LETRA Y ACORDES *'),
              const SizedBox(height: 12),
              FilledButton.icon(
                focusNode: _focoLetra,
                onPressed: _abrirEditorSimple,
                icon: const Icon(Icons.edit_outlined),
                label: Text(
                  _contenidoChordPro.trim().isEmpty
                      ? 'Escribir letra y acordes'
                      : 'Editar letra y acordes (cargado)',
                ),
              ),
              if (_faltaLetra && _contenidoChordPro.trim().isEmpty)
                const ErrorCampo('Falta cargar la letra y los acordes'),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: _abrirEditorChordPro,
                  child: const Text('¿Ya tienes el archivo ChordPro? Pegarlo'),
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _guardando ? null : _guardar,
                child: _guardando
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(_editando ? 'Guardar cambios' : 'Guardar alabanza'),
              ),
              const SizedBox(height: 4),
              Text(
                '* obligatorio',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Text(
                'Se descarga una copia local automáticamente.',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
