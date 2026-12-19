import '../../core/formato_fecha.dart';
import '../../core/theme/app_theme.dart';
import '../../models/bloque_setlist.dart';
import '../../models/ritmo.dart';
import '../../models/equipo.dart';
import '../../repositories/miembro_repository.dart';
import '../../services/autenticacion_service.dart';
import '../../services/preferencias_service.dart';
import '../../widgets/toast_unisono.dart';
import 'acciones_actividad.dart';
import 'bloques_setlist_sheet.dart';
import 'editor_bloques.dart';
import 'borrador_setlist.dart';
import 'componentes_setlist.dart';
import 'package:app_alabanzas/widgets/error_campo.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/cancion.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';
import 'package:app_alabanzas/repositories/actividad_repository.dart';
import 'package:app_alabanzas/screens/actividades/actividad_utils.dart';
import 'package:app_alabanzas/screens/actividades/detalle_actividad_screen.dart';
import 'package:app_alabanzas/widgets/acciones_dialogo.dart';
import 'package:app_alabanzas/widgets/espera_con_aviso.dart';
import 'package:app_alabanzas/widgets/selector_tonalidad.dart';

/// Crea, edita o duplica una actividad en un borrador local.
class AgregarActividadScreen extends StatefulWidget {
  const AgregarActividadScreen({
    super.key,
    this.actividadExistente,
    this.duplicarDesde,
    this.fechaInicial,
  }) : assert(
          actividadExistente == null || duplicarDesde == null,
          'No se puede editar y duplicar al mismo tiempo.',
        );

  final Actividad? actividadExistente;
  final Actividad? duplicarDesde;

  /// Al crear desde Inicio se conserva el día y se propone la hora del
  /// último servicio del equipo, o las 19:00 si aún no hay historial.
  final DateTime? fechaInicial;

  @override
  State<AgregarActividadScreen> createState() => _AgregarActividadScreenState();
}

typedef _DatosFormulario = ({
  List<Cancion> canciones,
  List<Miembro> miembros,
  List<Ritmo> ritmos,
  List<Actividad> anteriores,
  List<PlantillaSetlist> plantillas,
  Miembro? yo
});

class _AgregarActividadScreenState extends State<AgregarActividadScreen> {
  final _nombreController = ControlCampo();
  late DateTime _fecha;
  late BorradorSetlist _datos;
  late Actividad _inicio;
  PlantillaSetlist? _plantilla;
  bool _guardando = false;
  late Future<_DatosFormulario> _futuro = _cargar();
  bool get _edita => widget.actividadExistente != null;
  String get _titulo => _edita
      ? 'Editar actividad'
      : widget.duplicarDesde != null
          ? 'Duplicar actividad'
          : 'Nueva actividad';
  Actividad get _actual => Actividad(
      id: widget.actividadExistente?.id ?? '',
      nombre: _nombreController.text.trim(),
      fecha: _fecha,
      bloques: _datos.ordenados,
      setlist: _datos.entradas);

  Future<_DatosFormulario> _cargar() async {
    final preferencias = context.read<PreferenciasService>();
    final equipo = context.read<Equipo>().id;
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    final (canciones, miembros, ritmos, historial, plantillas, yo) = await (
      context.read<Repositorio<Cancion>>().fetchAll(),
      context.read<Repositorio<Miembro>>().fetchAll(),
      context.read<Repositorio<Ritmo>>().fetchAll(),
      context.read<Repositorio<Actividad>>().fetchAll(),
      context.read<Repositorio<PlantillaSetlist>>().fetchAll(),
      uid == null ? Future<Miembro?>.value() : context.read<MiembroRepository>().buscarPorUid(uid)
    ).wait;
    final anteriores = historial.where((a) => a.fecha.isBefore(DateTime.now())).toList()
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    final generos = [...ritmos]..sort((a, b) => a.nombre.compareTo(b.nombre));
    final opciones = [...plantillas]..sort((a, b) => a.nombre.compareTo(b.nombre));
    final resultado = (
      canciones: canciones,
      miembros: miembros,
      ritmos: generos,
      anteriores: anteriores,
      plantillas: opciones,
      yo: yo
    );
    if (!mounted) return resultado;
    final original = widget.actividadExistente ?? widget.duplicarDesde;
    if (original != null) {
      _nombreController.text = _edita ? original.nombre : 'Copia de ${original.nombre}';
      _fecha = original.fecha;
      if (!_edita) {
        while (!_fecha.isAfter(DateTime.now())) {
          _fecha = DateUtils.addDaysToDate(_fecha, 7)
              .copyWith(hour: original.fecha.hour, minute: original.fecha.minute);
        }
      }
      _datos = BorradorSetlist.desde(original);
    } else {
      final dia = widget.fechaInicial ?? DateTime.now();
      final ultima = anteriores.firstOrNull?.fecha;
      _fecha = DateTime(dia.year, dia.month, dia.day, ultima?.hour ?? 19, ultima?.minute ?? 0);
      final id = preferencias.plantillaSetlist(equipo);
      _plantilla = opciones.where((p) => p.id == id).firstOrNull ?? opciones.firstOrNull;
      _datos = BorradorSetlist(_plantilla?.bloques ?? bloquesIniciales(generos), []);
    }
    _inicio = _actual;
    return resultado;
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  void _dia(DateTime d) =>
      setState(() => _fecha = DateTime(d.year, d.month, d.day, _fecha.hour, _fecha.minute));
  Future<void> _elegirFecha() async {
    final dia = await showDatePicker(
        context: context, initialDate: _fecha, firstDate: DateTime(1900), lastDate: DateTime(2200));
    if (dia != null && mounted) _dia(dia);
  }

  Future<void> _elegirHora() async {
    final hora =
        await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_fecha));
    if (hora != null && mounted) {
      setState(() => _fecha = _fecha.copyWith(
          hour: hora.hour, minute: hora.minute, second: 0, millisecond: 0, microsecond: 0));
    }
  }

  Future<void> _cerrar() async {
    if (_guardando) return;
    if (_inicio != _actual &&
        !await confirmar(context,
            titulo: '¿Descartar los cambios?',
            mensaje: 'Los cambios que hiciste en esta actividad no se guardarán.',
            textoCancelar: 'Seguir editando',
            textoConfirmar: 'Descartar',
            tipo: TipoDialogo.destructivo)) {
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    if (_nombreController.text.trim().isEmpty) {
      _nombreController.marcar('Falta el nombre de la actividad', () => setState(() {}));
      return;
    }
    final repo = context.read<ActividadRepository>();
    final nav = Navigator.of(context);
    setState(() => _guardando = true);
    try {
      if (_edita) {
        await repo.guardarPrograma(_actual);
        if (mounted) nav.pop();
      } else {
        final id = await repo.crear(_actual);
        if (mounted) {
          nav.pushReplacement(
              MaterialPageRoute(builder: (_) => DetalleActividadScreen(actividadId: id)));
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _guardando = false);
        mostrarToast(context, 'No se pudo guardar la actividad', tipo: TipoToast.error);
      }
    }
  }

  Future<void> _bloques(_DatosFormulario d) async {
    final resultado = await showModalBottomSheet<ResultadoBloques>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (_) => BloquesSetlistSheet(
            datos: _datos, ritmos: d.ritmos, plantillas: d.plantillas, plantilla: _plantilla));
    if (resultado == null || !mounted) return;
    setState(() {
      _datos = resultado.datos;
      _plantilla = resultado.plantilla;
    });
    if (_plantilla != null) {
      await context
          .read<PreferenciasService>()
          .recordarPlantilla(context.read<Equipo>().id, _plantilla!.id);
    }
  }

  Future<void> _nuevo(_DatosFormulario d) async {
    final b = await editarBloque(context, d.ritmos, orden: _datos.bloques.length);
    if (b != null && mounted) setState(() => _datos.agregar(b));
  }

  Future<void> _agregar(_DatosFormulario d, [BloqueSetlist? bloque]) async {
    if (d.canciones.isEmpty) {
      mostrarToast(context, 'Agrega una alabanza al repertorio primero');
      return;
    }
    if (_datos.bloques.isEmpty) {
      await _nuevo(d);
      if (!mounted || _datos.bloques.isEmpty) return;
    }
    final entrada = await showDialog<SetlistEntry>(
        context: context,
        builder: (_) =>
            _DialogoEntradaSetlist(canciones: d.canciones, miembros: d.miembros, bloque: bloque));
    if (!mounted || entrada == null) return;
    final cancion = d.canciones.firstWhere((c) => c.id == entrada.cancionId);
    final id = bloque?.id ?? bloqueSugerido(cancion, _datos.ordenados) ?? _datos.bloques.first.id;
    setState(() =>
        _datos.filas[id]!.add(entrada.copyWith(bloqueId: id, orden: _datos.filas[id]!.length)));
  }

  Future<void> _eliminar(Miembro yo) async {
    if (await eliminarActividad(context, widget.actividadExistente!, yo) && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_DatosFormulario>(
      future: _futuro,
      builder: (context, snap) {
        final d = snap.data;
        if (d == null) {
          return Scaffold(
              appBar: AppBar(title: Text(_titulo)),
              body: snap.hasError
                  ? Center(
                      child: TextButton(
                          onPressed: () => setState(() => _futuro = _cargar()),
                          child: const Text('No se pudo cargar. Reintentar')))
                  : EsperaConAviso(onReintentar: () => setState(() => _futuro = _cargar())));
        }
        final tema = Theme.of(context);
        final yo = d.yo;
        final azul = azulSetlist(context);
        final estiloTitulo =
            tema.textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w800);
        return PopScope(
            canPop: false,
            onPopInvokedWithResult: (salio, _) {
              if (!salio) _cerrar();
            },
            child: Scaffold(
                appBar: AppBar(
                    titleSpacing: 0,
                    leading: IconButton(
                        onPressed: _guardando ? null : _cerrar,
                        tooltip: 'Cerrar',
                        icon: const Icon(Icons.close)),
                    title: Text(_titulo, style: estiloTitulo),
                    actions: [
                      TextButton(
                          onPressed: _guardando ? null : _guardar,
                          style: TextButton.styleFrom(foregroundColor: azul),
                          child: Text(_edita ? 'Guardar' : 'Crear'))
                    ]),
                bottomNavigationBar: SafeArea(
                    top: false,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                        child: FilledButton(
                            style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12))),
                            onPressed: _guardando ? null : _guardar,
                            child: Text(_guardando
                                ? 'Guardando…'
                                : _edita
                                    ? 'Guardar cambios'
                                    : 'Crear actividad')))),
                body: AbsorbPointer(
                    absorbing: _guardando,
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          TextField(
                              controller: _nombreController,
                              focusNode: _nombreController.foco,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: _nombreController.decorar(const InputDecoration(
                                  labelText: 'Nombre *', hintText: 'Ej. Culto dominical'))),
                          const SizedBox(height: 18),
                          const Text('Cuándo *', style: TextStyle(fontWeight: FontWeight.w700)),
                          _fechas(),
                          const SizedBox(height: 18),
                          Row(children: [
                            Expanded(
                                child: Text(
                                    'SETLIST · ${cantidadAlabanzas(_datos.entradas.length).toUpperCase()}',
                                    style: TextStyle(
                                        color: azul,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        letterSpacing: 0.5))),
                            TextButton(
                                onPressed: () => _bloques(d), child: const Text('Editar bloques'))
                          ]),
                          EditorBloques(
                              datos: _datos,
                              ritmos: d.ritmos,
                              canciones: d.canciones,
                              miembros: d.miembros,
                              agregar: (b) => _agregar(d, b),
                              cambiar: () => setState(() {})),
                          MarcoPunteado(
                              child: TextButton.icon(
                                  onPressed: () => _nuevo(d),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Nuevo bloque'))),
                          TextButton.icon(
                              onPressed: () => _agregar(d),
                              icon: const Icon(Icons.library_music_outlined),
                              label: const Text('Agregar al setlist')),
                          Text(
                              'Tú decides los bloques y su orden. Cada uno filtra qué alabanzas te ofrece al tocar +. Mantén presionada una alabanza para ver su resumen. Toca el enlace entre dos para engancharlas o soltarlas.',
                              style: TextStyle(
                                  fontSize: 12, color: tema.colorScheme.onSurfaceVariant)),
                          if (_edita && yo != null && puedeEliminarActividades(yo))
                            TextButton.icon(
                                onPressed:
                                    widget.actividadExistente!.enVivo ? null : () => _eliminar(yo),
                                style: TextButton.styleFrom(
                                    foregroundColor: ColoresAviso.of(context).peligroTexto),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Eliminar actividad'))
                        ])))));
      });

  Widget _fechas() {
    final hoy = DateUtils.dateOnly(DateTime.now());
    final manana = DateUtils.addDaysToDate(hoy, 1);
    final domingo = DateUtils.addDaysToDate(hoy, 7 - hoy.weekday + (hoy.weekday >= 6 ? 7 : 0));
    String corto(DateTime d) => diasSemana[d.weekday - 1].substring(0, 3);
    String dia(DateTime d) => '${corto(d)[0].toUpperCase()}${corto(d).substring(1)} ${d.day}';
    Widget ficha(DateTime fecha, String texto) => ChoiceChip(
        showCheckmark: false,
        label: Text(texto),
        selected: DateUtils.isSameDay(fecha, _fecha),
        onSelected: (_) => _dia(fecha));
    Widget campo(String titulo, String valor, IconData icono, VoidCallback elegir) => Expanded(
        child: InkWell(
            onTap: elegir,
            child: InputDecorator(
                decoration: InputDecoration(
                    labelText: titulo,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12)),
                child: Row(children: [
                  Icon(icono, size: 17),
                  const SizedBox(width: 5),
                  Expanded(
                      child: Text(valor,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))
                ]))));
    return Column(children: [
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(spacing: 6, children: [
            ficha(hoy, 'Hoy · ${corto(hoy)} ${hoy.day}'),
            ficha(manana, 'Mañana · ${corto(manana)} ${manana.day}'),
            ficha(domingo, dia(domingo)),
            ActionChip(label: const Text('Otra fecha…'), onPressed: _elegirFecha)
          ])),
      const SizedBox(height: 12),
      Row(spacing: 8, children: [
        campo('Fecha', '${dia(_fecha)} de ${meses[_fecha.month - 1].substring(0, 3)}.',
            Icons.calendar_today_outlined, _elegirFecha),
        campo('Hora', TimeOfDay.fromDateTime(_fecha).format(context), Icons.schedule, _elegirHora)
      ])
    ]);
  }
}

class _DialogoEntradaSetlist extends StatefulWidget {
  const _DialogoEntradaSetlist({required this.canciones, required this.miembros, this.bloque});
  final BloqueSetlist? bloque;

  final List<Cancion> canciones;
  final List<Miembro> miembros;

  @override
  State<_DialogoEntradaSetlist> createState() => _DialogoEntradaSetlistState();
}

class _DialogoEntradaSetlistState extends State<_DialogoEntradaSetlist> {
  late final filtradas =
      widget.canciones.where((c) => widget.bloque?.ritmoIds.contains(c.ritmoId) ?? false).toList();
  late bool verTodo = filtradas.isEmpty;
  late Cancion _cancion = verTodo ? widget.canciones.first : filtradas.first;
  String _cantanteId = '';
  int _tonoAsignado = 0;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final tonoResultante = transponerTono(_cancion.tonoOriginal, _tonoAsignado);

    return AlertDialog(
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      title: EncabezadoDialogo(
          widget.bloque == null ? 'Agregar al setlist' : 'Agregar a ${widget.bloque!.nombre}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.bloque?.ritmoIds.isNotEmpty ?? false)
              FilterChip(
                  label: const Text('Ver todo el repertorio'),
                  selected: verTodo,
                  onSelected: filtradas.isEmpty
                      ? null
                      : (v) => setState(() {
                            verTodo = v;
                            if (!v && !filtradas.contains(_cancion)) {
                              _cancion = filtradas.first;
                              _tonoAsignado = 0;
                            }
                          })),
            DropdownButtonFormField<Cancion>(
              isExpanded: true,
              initialValue: _cancion,
              decoration: const InputDecoration(labelText: 'Canción'),
              items: [
                for (final c in verTodo ? widget.canciones : filtradas)
                  DropdownMenuItem(value: c, child: Text(c.titulo)),
              ],
              onChanged: (valor) => setState(() {
                if (valor != null) {
                  _cancion = valor;
                  _tonoAsignado = 0;
                }
              }),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _cantanteId,
              decoration: const InputDecoration(labelText: 'Cantante (opcional)'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Sin asignar')),
                for (final m in widget.miembros)
                  DropdownMenuItem(value: m.id, child: Text(m.nombre)),
              ],
              onChanged: (valor) => setState(() => _cantanteId = valor ?? ''),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text('Tono para este día', style: tema.textTheme.labelLarge),
                SelectorTonalidad(
                  tono: tonoResultante,
                  onBajar: () => setState(() => _tonoAsignado--),
                  onSubir: () => setState(() => _tonoAsignado++),
                ),
              ],
            ),
            if (_tonoAsignado != 0) ...[
              const SizedBox(height: 4),
              Text(
                'Original ${_cancion.tonoOriginal}',
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
      actions: [
        AccionesDialogo(
          textoSecundario: 'Cancelar',
          onSecundario: () => Navigator.of(context).pop(),
          textoPrimario: 'Agregar',
          onPrimario: () => Navigator.of(context).pop(
            SetlistEntry(
              cancionId: _cancion.id,
              orden: 0,
              cantanteId: _cantanteId,
              tonoAsignado: _tonoAsignado,
            ),
          ),
        ),
      ],
    );
  }
}
