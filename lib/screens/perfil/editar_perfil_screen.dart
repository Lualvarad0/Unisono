import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/formato_fecha.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/widgets/acciones_dialogo.dart';
import 'package:app_alabanzas/widgets/encabezado_seccion.dart';
import 'package:app_alabanzas/widgets/selector_segmentado.dart';

/// Pantalla completa para editar el perfil propio — no un diálogo
/// flotante: entra con la flecha de volver como cualquier otra pantalla
/// de la app (Nueva actividad, Nueva alabanza), y las ventanas flotantes
/// quedan reservadas para avisos puntuales, como el de cambios sin
/// guardar al querer salir (`PopScope` de acá abajo).
class EditarPerfilScreen extends StatefulWidget {
  const EditarPerfilScreen({super.key, required this.miembro});

  final Miembro miembro;

  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

/// Nombres fijos del selector, sin contar "Otro" — la válvula de escape
/// de `instrumentosPredefinidos`, no un instrumento en sí mismo.
final _opcionesFijas =
    instrumentosPredefinidos.where((o) => o != 'Otro').toSet();

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  late final _nombreController =
      TextEditingController(text: widget.miembro.nombre);
  late final _apellidoController =
      TextEditingController(text: widget.miembro.apellido);
  late final _telefonoController =
      TextEditingController(text: widget.miembro.telefono ?? '');
  // `null` = sin definir, 'Otro' = el texto libre de abajo, cualquier
  // otro valor = una de las opciones fijas tal cual. Si lo que ya tenía
  // guardado no es ninguna de las fijas (dato viejo, texto libre de
  // antes de este selector), se interpreta como "Otro" con ese texto.
  late String? _instrumentoSeleccionado = widget.miembro.instrumento == null ||
          widget.miembro.instrumento!.isEmpty
      ? null
      : (_opcionesFijas.contains(widget.miembro.instrumento)
          ? widget.miembro.instrumento
          : 'Otro');
  late final _otroInstrumentoController = TextEditingController(
    text: _instrumentoSeleccionado == 'Otro' ? widget.miembro.instrumento! : '',
  );
  late DateTime? _fechaNacimiento = widget.miembro.fechaNacimiento;
  late NivelInstrumento? _nivel = widget.miembro.nivelInstrumento;
  late final Set<RolMiembro> _roles = {...widget.miembro.roles};
  bool _guardando = false;

  /// El instrumento final a guardar: el texto libre si se eligió "Otro"
  /// (nunca la palabra "Otro" misma), la opción fija tal cual si no.
  String? get _instrumentoFinal {
    final elegido = _instrumentoSeleccionado;
    if (elegido == null) return null;
    if (elegido != 'Otro') return elegido;
    final texto = _otroInstrumentoController.text.trim();
    return texto.isEmpty ? null : texto;
  }

  bool get _sucio =>
      _nombreController.text.trim() != widget.miembro.nombre ||
      _apellidoController.text.trim() != widget.miembro.apellido ||
      _instrumentoFinal != widget.miembro.instrumento ||
      _telefonoController.text.trim() != (widget.miembro.telefono ?? '') ||
      _fechaNacimiento != widget.miembro.fechaNacimiento ||
      _nivel != widget.miembro.nivelInstrumento ||
      !setEquals(_roles, widget.miembro.roles.toSet());

  @override
  void dispose() {
    _nombreController.dispose();
    _apellidoController.dispose();
    _otroInstrumentoController.dispose();
    _telefonoController.dispose();
    super.dispose();
  }

  Future<void> _elegirFechaNacimiento() async {
    final elegido = await showDatePicker(
      context: context,
      initialDate: _fechaNacimiento ?? DateTime(DateTime.now().year - 25),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
    );
    if (elegido != null) setState(() => _fechaNacimiento = elegido);
  }

  /// La única ventana flotante de esta pantalla: un aviso puntual, no un
  /// formulario — justo la distinción que separa "diálogo" de "pantalla".
  Future<bool> _confirmarDescartar() async {
    final descartar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Descartar cambios?'),
        content: const Text('Todavía no guardaste lo que editaste acá.'),
        actions: [
          AccionesDialogo(
            textoSecundario: 'Seguir editando',
            onSecundario: () => Navigator.of(context).pop(false),
            textoPrimario: 'Descartar',
            onPrimario: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    return descartar ?? false;
  }

  Future<void> _guardar() async {
    final nombre = _nombreController.text.trim();
    if (nombre.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Falta tu nombre.')),
      );
      return;
    }
    if (_instrumentoSeleccionado == 'Otro' &&
        _otroInstrumentoController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Indicá cuál es tu instrumento.')),
      );
      return;
    }
    setState(() => _guardando = true);
    final repositorio = context.read<MiembroRepository>();
    final instrumento = _instrumentoFinal;
    final telefono = _telefonoController.text.trim();
    // El número ("Guitarra 2") se recalcula solo cuando hace falta: si
    // el instrumento cambió (puede haber pasado a compartirlo con
    // alguien, o haber dejado de hacerlo) o si todavía no tenía uno
    // asignado (perfil viejo, de antes de este selector). Si no cambió,
    // se respeta el que ya tenía — incluida una reasignación manual del
    // líder — para no pisarla cada vez que alguien guarda su perfil por
    // cualquier otro motivo.
    final ordenInstrumento = instrumento == null
        ? null
        : (instrumento != widget.miembro.instrumento ||
                widget.miembro.ordenInstrumento == null)
            ? await repositorio.siguienteOrdenInstrumento(
                instrumento,
                excluirMiembroId: widget.miembro.id,
              )
            : widget.miembro.ordenInstrumento;
    final actualizado = Miembro(
      id: widget.miembro.id,
      nombre: nombre,
      apellido: _apellidoController.text.trim(),
      roles: _roles.toList(),
      uid: widget.miembro.uid,
      fechaNacimiento: _fechaNacimiento,
      telefono: telefono.isEmpty ? null : telefono,
      instrumento: instrumento,
      ordenInstrumento: ordenInstrumento,
      nivelInstrumento: _nivel,
      fotoUrl: widget.miembro.fotoUrl,
      fcmToken: widget.miembro.fcmToken,
    );
    await repositorio.actualizar(widget.miembro.id, actualizado);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _manejarPop(bool didPop, void result) async {
    if (didPop) return;
    final descartar = await _confirmarDescartar();
    if (!descartar || !mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PopScope<void>(
      canPop: !_sucio,
      onPopInvokedWithResult: _manejarPop,
      child: Scaffold(
        appBar: AppBar(title: const Text('Editar perfil')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const EncabezadoSeccion('DATOS PERSONALES'),
            const SizedBox(height: 12),
            TextField(
              controller: _nombreController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nombre *'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _apellidoController,
              decoration: const InputDecoration(labelText: 'Apellido'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _elegirFechaNacimiento,
              borderRadius: BorderRadius.circular(8),
              child: InputDecorator(
                decoration:
                    const InputDecoration(labelText: 'Fecha de nacimiento'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _fechaNacimiento == null
                          ? 'Sin definir'
                          : formatearFechaLarga(_fechaNacimiento!),
                    ),
                    Icon(Icons.cake_outlined,
                        size: 20, color: tema.colorScheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _telefonoController,
              decoration: const InputDecoration(labelText: 'Teléfono'),
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 28),
            const EncabezadoSeccion('MÚSICA'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: _instrumentoSeleccionado,
              decoration: const InputDecoration(labelText: 'Instrumento'),
              hint: const Text('Sin definir'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Sin definir')),
                for (final opcion in instrumentosPredefinidos)
                  DropdownMenuItem(value: opcion, child: Text(opcion)),
              ],
              onChanged: (valor) =>
                  setState(() => _instrumentoSeleccionado = valor),
            ),
            if (_instrumentoSeleccionado == 'Otro') ...[
              const SizedBox(height: 16),
              TextField(
                controller: _otroInstrumentoController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Cuál',
                  hintText: 'Ej. Pandereta, Violín',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 16),
            Text('Nivel', style: tema.textTheme.labelLarge),
            const SizedBox(height: 8),
            SelectorSegmentado<NivelInstrumento?>(
              opciones: NivelInstrumento.values,
              etiqueta: (nivel) => nivel!.nombreVisible,
              valor: _nivel,
              onCambiar: (nivel) => setState(() => _nivel = nivel),
            ),
            const SizedBox(height: 28),
            const EncabezadoSeccion('ROLES'),
            const SizedBox(height: 12),
            SelectorSegmentadoMultiple<RolMiembro>(
              opciones: RolMiembro.values,
              etiqueta: (rol) => rol.nombreVisible,
              valores: _roles,
              onCambiar: (rol) => setState(() {
                if (_roles.contains(rol)) {
                  _roles.remove(rol);
                } else {
                  _roles.add(rol);
                }
              }),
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
                  : const Text('Guardar cambios'),
            ),
          ],
        ),
      ),
    );
  }
}
