import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/screens/equipo/invitar_miembro_screen.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/widgets/acciones_dialogo.dart';
import 'package:app_alabanzas/widgets/encabezado_seccion.dart';
import 'package:app_alabanzas/widgets/espera_con_aviso.dart';
import 'package:app_alabanzas/widgets/visor_foto.dart';

/// "Mi equipo": la lista de integrantes con sus roles. Cualquiera la puede
/// ver; solo quien tiene el rol Líder puede tocar a alguien para cambiarle
/// los roles — el resto la ve de solo lectura.
class EquipoScreen extends StatelessWidget {
  const EquipoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;

    return FutureBuilder<Miembro?>(
      future: uid == null
          ? null
          : context.read<MiembroRepository>().buscarPorUid(uid),
      builder: (context, snapshotYo) {
        final esLider =
            snapshotYo.data?.roles.contains(RolMiembro.lider) ?? false;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Mi equipo'),
            actions: [
              if (esLider)
                IconButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const InvitarMiembroScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.person_add_outlined),
                  tooltip: 'Invitar integrante',
                ),
            ],
          ),
          body: StreamBuilder<List<Miembro>>(
            stream: context.read<Repositorio<Miembro>>().watchAll(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const EsperaConAviso();
              }
              final integrantes = [...snapshot.data!]
                ..sort((a, b) => a.nombre.compareTo(b.nombre));
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const _TarjetaCodigo(),
                  const SizedBox(height: 16),
                  if (integrantes.isEmpty)
                    const Center(child: Text('Todavía no hay integrantes.'))
                  else
                    for (final miembro in integrantes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _TarjetaMiembro(
                          miembro: miembro,
                          equipo: integrantes,
                          esVos: miembro.uid == uid,
                          editable: esLider,
                        ),
                      ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// El código de 6 caracteres para que alguien nuevo se una a este mismo
/// equipo (ver `ElegirEquipoScreen`, "Unirme con un código") — visible
/// para cualquiera, no solo el líder: cualquiera del equipo puede
/// invitar, no hace falta pedirle el código justo a quien lo armó.
class _TarjetaCodigo extends StatelessWidget {
  const _TarjetaCodigo();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final codigo = context.watch<Equipo>().codigo;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EncabezadoSeccion('CÓDIGO DEL EQUIPO'),
                  const SizedBox(height: 4),
                  Text(
                    codigo,
                    style: tema.textTheme.headlineSmall?.copyWith(letterSpacing: 4),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy_outlined),
              tooltip: 'Copiar código',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: codigo));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Código copiado')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaMiembro extends StatelessWidget {
  const _TarjetaMiembro({
    required this.miembro,
    required this.equipo,
    required this.esVos,
    required this.editable,
  });

  final Miembro miembro;

  /// Todo el equipo — hace falta para la etiqueta del instrumento
  /// ("Guitarra 2") y para saber con quién se reparte el instrumento al
  /// reasignar la posición.
  final List<Miembro> equipo;
  final bool esVos;
  final bool editable;

  /// Compañeros con el mismo instrumento (se incluye a `miembro`),
  /// ordenados de forma estable (por posición ya asignada, y si no por
  /// nombre) — ese orden ES la numeración 1..N que se muestra y edita,
  /// así que corrige sola cualquier dato viejo sin posición asignada.
  List<Miembro> _grupoInstrumento() {
    final propio = miembro.instrumento;
    if (propio == null || propio.isEmpty) return [miembro];
    final grupo = equipo.where((m) => m.instrumento == propio).toList()
      ..sort((a, b) {
        final oa = a.ordenInstrumento ?? (1 << 30);
        final ob = b.ordenInstrumento ?? (1 << 30);
        if (oa != ob) return oa.compareTo(ob);
        return a.nombre.compareTo(b.nombre);
      });
    return grupo;
  }

  Future<void> _editar(BuildContext context) async {
    final repositorio = context.read<MiembroRepository>();
    final grupo = _grupoInstrumento();
    final posicionActual = grupo.indexWhere((m) => m.id == miembro.id) + 1;
    final resultado = await showDialog<_ResultadoDialogoMiembro>(
      context: context,
      builder: (_) => _DialogoEditarMiembro(
        nombreIntegrante: miembro.nombre,
        // Nunca a uno mismo — eliminarse del equipo siendo el único
        // líder lo dejaría sin nadie que pueda revertirlo.
        puedeEliminar: !esVos,
        rolesIniciales: miembro.roles,
        instrumento: miembro.instrumento,
        tamanoGrupo: grupo.length,
        posicionInicial: grupo.length > 1 ? posicionActual : null,
      ),
    );
    if (resultado == null) return;
    if (resultado.eliminar) {
      await repositorio.eliminar(miembro.id);
      return;
    }
    if (!setEquals(resultado.roles.toSet(), miembro.roles.toSet())) {
      await repositorio.actualizar(miembro.id, miembro.copyWith(roles: resultado.roles));
    }
    final nuevaPosicion = resultado.posicion;
    if (nuevaPosicion == null || nuevaPosicion == posicionActual) return;
    // Reasignación del líder: intercambia la posición de `miembro` con
    // quien la tuviera, y de paso deja a todo el grupo con una
    // numeración 1..N prolija (ver orden de `_grupoInstrumento`) — así
    // un dato viejo sin posición asignada se corrige solo la primera
    // vez que el líder abre este diálogo para ese grupo.
    for (var i = 0; i < grupo.length; i++) {
      final integrante = grupo[i];
      final posicionFinal = integrante.id == miembro.id
          ? nuevaPosicion
          : (i + 1 == nuevaPosicion ? posicionActual : i + 1);
      if (integrante.ordenInstrumento != posicionFinal) {
        await repositorio.actualizar(
          integrante.id,
          integrante.copyWith(ordenInstrumento: posicionFinal),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final iniciales = miembro.nombre.trim().isEmpty
        ? '?'
        : miembro.nombre.trim()[0].toUpperCase();

    final foto = miembro.fotoUrl;
    final etiquetaInstrumento = miembro.etiquetaInstrumento(equipo);
    return Card(
      child: ListTile(
        onTap: editable ? () => _editar(context) : null,
        leading: GestureDetector(
          onTap: foto == null ? null : () => mostrarFotoCompleta(context, foto),
          child: CircleAvatar(
            backgroundImage: foto == null ? null : NetworkImage(foto),
            child: foto == null ? Text(iniciales) : null,
          ),
        ),
        title: Text(esVos ? '${miembro.nombre} (vos)' : miembro.nombre),
        subtitle: Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            if (miembro.roles.isEmpty)
              Text(
                'Sin rol asignado',
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              )
            else
              for (final rol in miembro.roles)
                Chip(
                  label: Text(rol.nombreVisible),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
            if (etiquetaInstrumento != null)
              Chip(
                avatar: const Icon(Icons.music_note_outlined, size: 16),
                label: Text(etiquetaInstrumento),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
          ],
        ),
        trailing: editable ? const Icon(Icons.edit_outlined, size: 20) : null,
      ),
    );
  }
}

typedef _ResultadoDialogoMiembro = ({
  List<RolMiembro> roles,
  int? posicion,
  bool eliminar,
});

class _DialogoEditarMiembro extends StatefulWidget {
  const _DialogoEditarMiembro({
    required this.nombreIntegrante,
    required this.puedeEliminar,
    required this.rolesIniciales,
    required this.instrumento,
    required this.tamanoGrupo,
    required this.posicionInicial,
  });

  final String nombreIntegrante;

  /// `false` para uno mismo (ver `_TarjetaMiembro._editar`) — ahí no se
  /// muestra la opción de eliminar.
  final bool puedeEliminar;
  final List<RolMiembro> rolesIniciales;
  final String? instrumento;

  /// Cuántas personas comparten `instrumento` (incluido este miembro).
  final int tamanoGrupo;

  /// `null` cuando no hay nadie más con el mismo instrumento — ahí no
  /// tiene sentido mostrar un selector de posición (no hay con quién
  /// repartirse un número).
  final int? posicionInicial;

  @override
  State<_DialogoEditarMiembro> createState() => _DialogoEditarMiembroState();
}

class _DialogoEditarMiembroState extends State<_DialogoEditarMiembro> {
  late final Set<RolMiembro> _seleccionados = {...widget.rolesIniciales};
  late int? _posicion = widget.posicionInicial;

  /// Confirmación anidada (mismo patrón que `_confirmarSalirSinGuardar`
  /// en el editor de letras: `FilledButton` en rojo de error para la
  /// acción destructiva) — si confirma, cierra este diálogo entero con
  /// `eliminar: true` en vez de volver a mostrar el de edición.
  Future<void> _confirmarEliminar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Eliminar del equipo?'),
        content: Text(
          '${widget.nombreIntegrante} va a perder el acceso a este equipo '
          '— esto no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar == true && mounted) {
      Navigator.of(context).pop((
        roles: <RolMiembro>[],
        posicion: null,
        eliminar: true,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar integrante'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Roles', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final rol in RolMiembro.values)
                  FilterChip(
                    label: Text(rol.nombreVisible),
                    selected: _seleccionados.contains(rol),
                    onSelected: (marcado) => setState(() {
                      if (marcado) {
                        _seleccionados.add(rol);
                      } else {
                        _seleccionados.remove(rol);
                      }
                    }),
                  ),
              ],
            ),
            if (_posicion != null) ...[
              const SizedBox(height: 20),
              Text(
                'Posición de ${widget.instrumento}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Hay ${widget.tamanoGrupo} personas con este instrumento — '
                'elegí cuál es cuál.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: _posicion,
                items: [
                  for (var i = 1; i <= widget.tamanoGrupo; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text('${widget.instrumento} $i'),
                    ),
                ],
                onChanged: (valor) => setState(() => _posicion = valor),
              ),
            ],
            if (widget.puedeEliminar) ...[
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _confirmarEliminar,
                  icon: Icon(
                    Icons.person_remove_outlined,
                    size: 20,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  label: Text(
                    'Eliminar del equipo',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        AccionesDialogo(
          textoSecundario: 'Cancelar',
          onSecundario: () => Navigator.of(context).pop(),
          textoPrimario: 'Guardar',
          onPrimario: () => Navigator.of(context).pop((
            roles: _seleccionados.toList(),
            posicion: _posicion,
            eliminar: false,
          )),
        ),
      ],
    );
  }
}
