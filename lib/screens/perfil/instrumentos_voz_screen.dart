import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/miembro.dart';
import '../../repositories/miembro_repository.dart';
import '../../widgets/selector_segmentado.dart';
import '../../widgets/toast_unisono.dart';
import 'componentes_perfil.dart';

class InstrumentosVozScreen extends StatefulWidget {
  const InstrumentosVozScreen({super.key, required this.miembro});
  final Miembro miembro;
  @override
  State<InstrumentosVozScreen> createState() => _InstrumentosVozScreenState();
}

class _InstrumentosVozScreenState extends State<InstrumentosVozScreen> {
  late Miembro m = widget.miembro;
  bool guardando = false;
  Future<void> editar() async {
    final repo = context.read<MiembroRepository>();
    var nivel = m.nivelInstrumento;
    var opcion = m.instrumento;
    var otro = '';
    if (opcion != null && !instrumentosPredefinidos.contains(opcion)) {
      otro = opcion;
      opcion = 'Otro';
    }
    final guardar = await hojaPerfil<bool>(
        context,
        StatefulBuilder(
            builder: (ctx, actualizar) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      Text('Instrumento',
                          style: Theme.of(ctx).textTheme.titleLarge),
                      Wrap(spacing: 6, children: [
                        for (final t in instrumentosPredefinidos)
                          ChoiceChip(
                              label: Text(t),
                              selected: t == opcion,
                              onSelected: (v) =>
                                  actualizar(() => opcion = v ? t : null))
                      ]),
                      if (opcion == 'Otro')
                        TextFormField(
                            initialValue: otro,
                            decoration: const InputDecoration(
                                labelText: '¿Qué instrumento tocas?'),
                            onChanged: (v) =>
                                actualizar(() => otro = v.trim())),
                      if (opcion != null) ...[
                        const Text('Nivel'),
                        SelectorSegmentado<NivelInstrumento?>(
                            opciones: NivelInstrumento.values,
                            etiqueta: (n) => n!.nombreVisible,
                            valor: nivel,
                            onCambiar: (n) => actualizar(() => nivel = n))
                      ],
                      FilledButton(
                          onPressed: opcion == 'Otro' && otro.isEmpty
                              ? null
                              : () => Navigator.pop(ctx, true),
                          child: const Text('Guardar'))
                    ])));
    if (!mounted || guardar != true) return;
    setState(() => guardando = true);
    try {
      final actual = await repo.fetchById(m.id);
      if (actual == null || actual.uid != m.uid) {
        throw StateError('El perfil cambió');
      }
      final instrumento = opcion == 'Otro' ? otro : opcion;
      final orden = instrumento == null
          ? null
          : instrumento == actual.instrumento && actual.ordenInstrumento != null
              ? actual.ordenInstrumento
              : await repo.siguienteOrdenInstrumento(instrumento,
                  excluirMiembroId: m.id);
      final nuevo = Miembro(
          id: actual.id,
          uid: actual.uid,
          nombre: actual.nombre,
          apellido: actual.apellido,
          telefono: actual.telefono,
          roles: actual.roles,
          fechaNacimiento: actual.fechaNacimiento,
          fotoUrl: actual.fotoUrl,
          fcmToken: actual.fcmToken,
          instrumento: instrumento,
          ordenInstrumento: orden,
          nivelInstrumento: instrumento == null ? null : nivel);
      await repo.actualizar(m.id, nuevo);
      if (mounted) setState(() => m = nuevo);
    } catch (_) {
      if (mounted) {
        mostrarToast(context, 'No se pudo guardar tu instrumento',
            tipo: TipoToast.error);
      }
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) => PaginaPerfil('Instrumentos y voz', [
        GrupoPerfil('LO QUE TOCAS', [
          FilaPerfil(Icons.music_note_rounded,
              m.instrumento ?? 'Elegir instrumento', guardando ? null : editar,
              acento: Acento.azul,
              valor: [
                if (m.nivelInstrumento != null)
                  m.nivelInstrumento!.nombreVisible,
                if (m.instrumento != null && m.ordenInstrumento != null)
                  '${m.instrumento} ${m.ordenInstrumento} del equipo'
              ].join(' · '))
        ]),
        Text('Tu instrumento es el que se muestra en el equipo y en En vivo.',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant))
      ]);
}
