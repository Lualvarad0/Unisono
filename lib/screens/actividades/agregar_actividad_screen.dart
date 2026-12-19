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
import 'package:app_alabanzas/widgets/encabezado_seccion.dart';
import 'package:app_alabanzas/widgets/espera_con_aviso.dart';
import 'package:app_alabanzas/widgets/selector_tonalidad.dart';

/// Crear, editar o duplicar una Actividad: nombre, fecha/hora, y el
/// setlist — canciones en orden, cada una con cantante y tono asignados
/// para ese día puntual (no toca `Cancion.tonoOriginal`).
///
/// `actividadExistente` nulo = crear; no nulo = editar esa misma, mismo
/// patrón que `EditorSimpleScreen` con `contenidoInicial`.
/// `duplicarDesde` precarga nombre/fecha/setlist a partir de otra
/// Actividad, pero sigue siendo una creación: `actividadExistente` queda
/// nulo, así que al guardar sale un documento nuevo e independiente,
/// nunca se toca la original.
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

  /// Día a precargar al crear (ej. se tocó un día del calendario de
  /// Home sin actividad todavía) — la hora se ignora, queda fija a las
  /// 19:00 (hora típica de servicio) y se ajusta con `_elegirFecha` si
  /// hace falta otra. Se ignora si `actividadExistente` o
  /// `duplicarDesde` ya traen su propia fecha.
  final DateTime? fechaInicial;

  @override
  State<AgregarActividadScreen> createState() => _AgregarActividadScreenState();
}

typedef _DatosFormulario = ({List<Cancion> canciones, List<Miembro> miembros});

class _AgregarActividadScreenState extends State<AgregarActividadScreen> {
  final _nombreController = ControlCampo();
  late DateTime _fecha;
  late List<SetlistEntry> _entradas;
  bool _guardando = false;
  late Future<_DatosFormulario> _datosFuturo;

  @override
  void initState() {
    super.initState();
    final existente = widget.actividadExistente;
    final original = widget.duplicarDesde;
    if (original != null) {
      _nombreController.text = 'Copia de ${original.nombre}';
      _fecha = _proximaFechaFutura(original.fecha);
      _entradas = [...original.setlist];
    } else {
      _nombreController.text = existente?.nombre ?? '';
      final fechaInicial = widget.fechaInicial;
      _fecha = existente?.fecha ??
          (fechaInicial != null
              ? DateTime(fechaInicial.year, fechaInicial.month, fechaInicial.day, 19)
              : DateTime.now().add(const Duration(days: 1)));
      _entradas = [...?existente?.setlist];
    }
    _datosFuturo = _cargarDatos();
  }

  /// Misma hora/día de la semana que `fecha`, pero en el futuro — para que
  /// la copia de una Actividad no arranque precargada con una fecha ya
  /// pasada (el líder la termina de ajustar con `_elegirFecha` si hace
  /// falta otro día puntual).
  static DateTime _proximaFechaFutura(DateTime fecha) {
    var propuesta = fecha;
    while (!propuesta.isAfter(DateTime.now())) {
      propuesta = propuesta.add(const Duration(days: 7));
    }
    return propuesta;
  }

  Future<_DatosFormulario> _cargarDatos() async {
    final cancionRepositorio = context.read<Repositorio<Cancion>>();
    final miembroRepositorio = context.read<Repositorio<Miembro>>();
    final canciones = await cancionRepositorio.fetchAll();
    final miembros = await miembroRepositorio.fetchAll();
    return (canciones: canciones, miembros: miembros);
  }

  void _reintentarCarga() {
    setState(() => _datosFuturo = _cargarDatos());
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (fecha == null || !mounted) return;
    final hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_fecha),
    );
    if (hora == null || !mounted) return;
    setState(() {
      _fecha = DateTime(fecha.year, fecha.month, fecha.day, hora.hour, hora.minute);
    });
  }

  Future<void> _agregarCancion(_DatosFormulario datos) async {
    final entrada = await showDialog<SetlistEntry>(
      context: context,
      builder: (_) => _DialogoEntradaSetlist(
        canciones: datos.canciones,
        miembros: datos.miembros,
      ),
    );
    if (entrada == null) return;
    setState(() => _entradas.add(entrada));
  }

  void _quitarEntrada(int indice) {
    setState(() => _entradas.removeAt(indice));
  }

  void _reordenar(int viejo, int nuevo) {
    // `onReorderItem` (a diferencia de `onReorder`, deprecado) ya entrega
    // `nuevo` ajustado por el hueco que deja sacar el elemento de `viejo`
    // — no hace falta restarle 1 a mano cuando se mueve hacia abajo.
    setState(() {
      final entrada = _entradas.removeAt(viejo);
      _entradas.insert(nuevo, entrada);
    });
  }

  Future<void> _guardar() async {
    final nombre = _nombreController.text.trim();
    if (nombre.isEmpty) {
      _nombreController.marcar('Falta el nombre de la actividad', () => setState(() {}));
      return;
    }
    setState(() => _guardando = true);
    final repositorio = context.read<ActividadRepository>();
    final setlistOrdenado = [
      for (var i = 0; i < _entradas.length; i++) _entradas[i].copyWith(orden: i),
    ];
    final existente = widget.actividadExistente;
    if (existente == null) {
      final nuevoId = await repositorio.crear(
        Actividad(id: '', nombre: nombre, fecha: _fecha, setlist: setlistOrdenado),
      );
      if (!mounted) return;
      // Reemplaza esta pantalla (no la apila) para que "atrás" desde el
      // detalle nuevo vuelva a Setlists, no al formulario ya guardado.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => DetalleActividadScreen(actividadId: nuevoId),
        ),
      );
      return;
    }
    await repositorio.actualizar(
      existente.id,
      existente.copyWith(nombre: nombre, fecha: _fecha, setlist: setlistOrdenado),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final editando = widget.actividadExistente != null;
    final duplicando = widget.duplicarDesde != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          editando
              ? 'Editar actividad'
              : duplicando
                  ? 'Duplicar actividad'
                  : 'Nueva actividad',
        ),
      ),
      body: FutureBuilder<_DatosFormulario>(
        future: _datosFuturo,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return EsperaConAviso(onReintentar: _reintentarCarga);
          }
          final datos = snapshot.data!;
          final cancionPorId = {for (final c in datos.canciones) c.id: c};
          final nombrePorMiembroId = {
            for (final m in datos.miembros) m.id: m.nombre,
          };

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const EncabezadoSeccion('DATOS DE LA ACTIVIDAD'),
              const SizedBox(height: 12),
              TextField(
                focusNode: _nombreController.foco,
                controller: _nombreController,
                decoration: _nombreController.decorar(const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'Ej. Servicio dominical',
                )),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _elegirFecha,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Fecha y hora *'),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${formatearFechaActividad(_fecha)} · '
                        '${TimeOfDay.fromDateTime(_fecha).format(context)}',
                      ),
                      const Icon(Icons.calendar_today_outlined, size: 20),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const EncabezadoSeccion('SETLIST'),
                  TextButton.icon(
                    onPressed: datos.canciones.isEmpty ? null : () => _agregarCancion(datos),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar canción'),
                  ),
                ],
              ),
              if (_entradas.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    datos.canciones.isEmpty
                        ? 'Todavía no hay canciones en el repertorio para agregar.'
                        : 'Todavía no agregaste ninguna canción.',
                    style: tema.textTheme.bodyMedium
                        ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                )
              else
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _entradas.length,
                  onReorderItem: _reordenar,
                  itemBuilder: (context, i) {
                    final entrada = _entradas[i];
                    final cancion = cancionPorId[entrada.cancionId];
                    final tonoResultante = cancion == null
                        ? null
                        : transponerTono(cancion.tonoOriginal, entrada.tonoAsignado);
                    final cantante = nombrePorMiembroId[entrada.cantanteId];
                    final tieneCantante = cantante != null && cantante.isNotEmpty;
                    return Card(
                      key: ValueKey(i),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${i + 1}')),
                        title: Text(cancion?.titulo ?? 'Canción eliminada'),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (tonoResultante != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.music_note_outlined,
                                        size: 14, color: tema.colorScheme.onSurfaceVariant),
                                    const SizedBox(width: 4),
                                    Text('Tono: $tonoResultante'),
                                  ],
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.mic_outlined,
                                      size: 14, color: tema.colorScheme.onSurfaceVariant),
                                  const SizedBox(width: 4),
                                  Text(
                                    tieneCantante ? cantante : 'Sin cantante asignado',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        isThreeLine: tonoResultante != null,
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: 'Quitar',
                          onPressed: () => _quitarEntrada(i),
                        ),
                      ),
                    );
                  },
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
                    : Text(editando ? 'Guardar cambios' : 'Crear actividad'),
              ),
              const SizedBox(height: 4),
              Text(
                '* obligatorio',
                textAlign: TextAlign.center,
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ]),
          );
        },
      ),
    );
  }
}

class _DialogoEntradaSetlist extends StatefulWidget {
  const _DialogoEntradaSetlist({required this.canciones, required this.miembros});

  final List<Cancion> canciones;
  final List<Miembro> miembros;

  @override
  State<_DialogoEntradaSetlist> createState() => _DialogoEntradaSetlistState();
}

class _DialogoEntradaSetlistState extends State<_DialogoEntradaSetlist> {
  late Cancion _cancion = widget.canciones.first;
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
      title: const EncabezadoDialogo('Agregar canción'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<Cancion>(
              initialValue: _cancion,
              decoration: const InputDecoration(labelText: 'Canción'),
              items: [
                for (final c in widget.canciones) DropdownMenuItem(value: c, child: Text(c.titulo)),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
