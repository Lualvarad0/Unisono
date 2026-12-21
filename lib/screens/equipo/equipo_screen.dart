import 'package:app_alabanzas/widgets/toast_unisono.dart';
import 'package:app_alabanzas/widgets/dialogo_unisono.dart';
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

import 'package:app_alabanzas/widgets/espera_con_aviso.dart';
import '../perfil/componentes_perfil.dart';
import '../contenido/controles_alabanza.dart' show Punteado;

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
          return StreamBuilder<List<Miembro>>(
              stream: context.read<Repositorio<Miembro>>().watchAll(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const PaginaPerfil('Mi equipo', [EsperaConAviso()]);
                }
                final integrantes = [...snapshot.data!]
                  ..sort((a, b) => a.nombre.compareTo(b.nombre));
                final equipo = context.watch<Equipo>();
                final c = Theme.of(context).colorScheme;
                return PaginaPerfil('Mi equipo', [
                  CajaPerfil(Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            Text(equipo.nombre,
                                style: const TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.w800)),
                            Text(
                                integrantes.length == 1
                                    ? '1 integrante'
                                    : '${integrantes.length} integrantes',
                                style: TextStyle(color: c.onSurfaceVariant)),
                            const Divider(height: 1),
                            Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                children: [
                                  if (equipo.codigo.isNotEmpty) ...[
                                    Text(equipo.codigo,
                                        style: TextStyle(
                                            letterSpacing: 3,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: c.primary)),
                                    IconButton(
                                        tooltip: 'Copiar código',
                                        icon: const Icon(Icons.copy_outlined,
                                            size: 19),
                                        onPressed: () {
                                          Clipboard.setData(ClipboardData(
                                              text: equipo.codigo));
                                          mostrarToast(
                                              context, 'Código copiado',
                                              tipo: TipoToast.exito);
                                        })
                                  ],
                                  if (esLider)
                                    TextButton.icon(
                                        onPressed: () => abrirPerfil(context,
                                            const InvitarMiembroScreen()),
                                        icon: const Icon(
                                            Icons.person_add_outlined),
                                        label: const Text('Invitar integrante'))
                                ])
                          ]))),
                  _Composicion(integrantes),
                  if (integrantes.isEmpty)
                    const Text('Todavía no hay integrantes.')
                  else
                    GrupoPerfil('INTEGRANTES', [
                      for (final miembro in integrantes)
                        _TarjetaMiembro(
                            miembro: miembro,
                            equipo: integrantes,
                            esVos: uid != null && miembro.uid == uid,
                            editable: esLider)
                    ])
                ]);
              });
        });
  }
}

class _Composicion extends StatelessWidget {
  const _Composicion(this.integrantes);
  final List<Miembro> integrantes;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final cantidades = {
      for (final i in instrumentosPredefinidos)
        if (i != 'Otro') i: 0
    };
    for (final m in integrantes) {
      final nombre = m.instrumento?.trim();
      if (nombre != null && nombre.isNotEmpty) {
        cantidades[nombre] = (cantidades[nombre] ?? 0) + 1;
      }
    }
    final faltan = cantidades.keys.where((k) => cantidades[k] == 0).toList();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          const Text('Cómo está armado el equipo',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(spacing: 8, children: [
                for (final e in cantidades.entries)
                  Container(
                      key: ValueKey('instrumento-${e.key}'),
                      constraints: const BoxConstraints(minWidth: 84),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: e.value == 0
                              ? const Color(0xfffff4e0)
                              : c.primary.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(15)),
                      child: DefaultTextStyle(
                          style: TextStyle(
                              color: e.value == 0
                                  ? const Color(0xff8a5200)
                                  : c.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
                          child: Column(children: [
                            Text('${e.value}',
                                style: const TextStyle(
                                    fontSize: 22, fontWeight: FontWeight.w800)),
                            Text(e.key)
                          ])))
              ])),
          if (faltan.isNotEmpty)
            Text(
                'Te faltan ${faltan.join(", ")}. Invita a quien toque esos instrumentos.',
                style: TextStyle(color: c.onSurfaceVariant, fontSize: 13))
        ]);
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
      await repositorio.actualizar(
          miembro.id, miembro.copyWith(roles: resultado.roles));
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
    final instrumento = miembro.etiquetaInstrumento(equipo);
    final c = tema.colorScheme;
    return InkWell(
        onTap: editable ? () => _editar(context) : null,
        child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(spacing: 10, children: [
              AvatarPerfil(miembro, lado: 44),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                    Text('${miembro.nombreCompleto}${esVos ? " (tú)" : ""}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    Wrap(spacing: 5, runSpacing: 5, children: [
                      for (final t in [
                        for (final r in miembro.roles) r.nombreVisible,
                        if (instrumento != null) instrumento
                      ])
                        Container(
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: c.primary.withValues(alpha: .09)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            child: Text(t,
                                style: TextStyle(
                                    color: c.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600))),
                      if (miembro.uid?.isNotEmpty != true)
                        Punteado(Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            child: Text('Invitación pendiente',
                                style: TextStyle(
                                    color: c.onSurfaceVariant, fontSize: 12))))
                    ])
                  ])),
              if (editable)
                Icon(Icons.edit_outlined, size: 18, color: c.onSurfaceVariant)
            ])));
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
    final eliminar = await confirmar(context,
        titulo: '¿Eliminar del equipo?',
        mensaje:
            '${widget.nombreIntegrante} va a perder el acceso a este equipo — esto no se puede deshacer.',
        textoConfirmar: 'Eliminar',
        tipo: TipoDialogo.destructivo);
    if (eliminar && mounted) {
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
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      title: const EncabezadoDialogo('Editar integrante'),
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
                'elige cuál es cuál.',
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
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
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
