import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:provider/provider.dart';

import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/widgets/encabezado_seccion.dart';

/// Pantalla para que el líder invite a alguien nuevo al equipo: crea un
/// `Miembro` con nombre y rol pero sin `uid` — el mismo estado "sin
/// reclamar" que ya usa el flujo de "Unirme con un código"
/// (`ElegirEquipoScreen`). La persona invitada se suma con el código del
/// equipo (ver `EquipoScreen`, lo muestra arriba de todo) y ahí elige su
/// nombre de la lista en vez de quedar como "integrante nuevo".
class InvitarMiembroScreen extends StatefulWidget {
  const InvitarMiembroScreen({super.key});

  @override
  State<InvitarMiembroScreen> createState() => _InvitarMiembroScreenState();
}

class _InvitarMiembroScreenState extends State<InvitarMiembroScreen> {
  final _nombreController = TextEditingController();
  final _emailController = TextEditingController();
  final Set<RolMiembro> _roles = {};
  bool _invitando = false;

  @override
  void dispose() {
    _nombreController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String _mensajeErrorCorreo(FirebaseFunctionsException e) => switch (e.code) {
        'invalid-argument' => e.message ?? 'Ese correo no parece válido.',
        'resource-exhausted' =>
          'Demasiados intentos — esperá un momento y probá de nuevo.',
        _ => 'No se pudo mandar el correo, pero ya está en el equipo.',
      };

  Future<void> _invitar() async {
    final nombre = _nombreController.text.trim();
    if (nombre.isEmpty || _roles.isEmpty) return;
    setState(() => _invitando = true);
    final repositorio = context.read<MiembroRepository>();
    await repositorio.crear(
      Miembro(id: '', nombre: nombre, roles: _roles.toList()),
    );
    if (!mounted) return;
    final codigo = context.read<Equipo>().codigo;
    final rolTexto = _roles.map((r) => r.nombreVisible.toLowerCase()).join(' y ');
    final mensaje = 'Te sumamos a Unísono como $rolTexto. '
        'Descargá la app, tocá "Unirme con un código", usá $codigo y elegí '
        'tu nombre de la lista.';

    final email = _emailController.text.trim();
    String? errorCorreo;
    if (email.isNotEmpty) {
      try {
        await repositorio.invitarPorCorreo(
          email: email,
          nombreInvitado: nombre,
          rolTexto: rolTexto,
        );
      } on FirebaseFunctionsException catch (e) {
        errorCorreo = _mensajeErrorCorreo(e);
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          errorCorreo ??
              (email.isEmpty
                  ? '$nombre ya está en el equipo'
                  : '$nombre ya está en el equipo — le mandamos un correo'),
        ),
        action: SnackBarAction(
          label: 'Copiar mensaje',
          onPressed: () => Clipboard.setData(ClipboardData(text: mensaje)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nombreVacio = _nombreController.text.trim().isEmpty;
    final puedeInvitar = !nombreVacio && _roles.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Invitar integrante')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Se suma como un integrante sin cuenta todavía — cuando esa '
            'persona se registre en la app, va a elegir su nombre en la '
            'lista y quedar vinculada a este perfil.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          const EncabezadoSeccion('DATOS'),
          const SizedBox(height: 12),
          TextField(
            controller: _nombreController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre *'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 28),
          const EncabezadoSeccion('ROL *'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final rol in RolMiembro.values)
                FilterChip(
                  label: Text(rol.nombreVisible),
                  selected: _roles.contains(rol),
                  onSelected: (marcado) => setState(() {
                    if (marcado) {
                      _roles.add(rol);
                    } else {
                      _roles.remove(rol);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 28),
          const EncabezadoSeccion('CORREO (OPCIONAL)'),
          const SizedBox(height: 4),
          Text(
            'Si lo completás, además le mandamos el código por correo — '
            'si no, siempre podés compartirlo a mano con "Copiar mensaje".',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(labelText: 'Correo'),
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: (_invitando || !puedeInvitar) ? null : _invitar,
            child: _invitando
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : const Text('Invitar'),
          ),
        ],
      ),
    );
  }
}
