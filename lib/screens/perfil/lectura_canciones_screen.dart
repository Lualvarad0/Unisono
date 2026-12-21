import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/preferencias_service.dart';
import '../../services/chordpro/chordpro_parser.dart';
import '../../widgets/linea_chordpro_widget.dart';
import 'componentes_perfil.dart';

class LecturaCancionesScreen extends StatelessWidget {
  const LecturaCancionesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<PreferenciasService>();
    final escala = p.escalaTextoCancion.clamp(.85, 1.6);
    void ajustar(double valor) =>
        p.cambiarEscalaTextoCancion(valor.clamp(.85, 1.6));
    return PaginaPerfil('Lectura de canciones', [
      GrupoPerfil('ASÍ SE VE', [
        Padding(
            padding: const EdgeInsets.all(18),
            child: LineaChordProWidget(
                linea: ChordProParser.parseLinea(
                    '[G]Toda la [Am]tierra se inclina'),
                escala: escala,
                mostrarAcordes: p.mostrarAcordes))
      ]),
      GrupoPerfil('TAMAÑO DE LETRA', [
        Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                TextButton(
                    onPressed: escala > .85 ? () => ajustar(escala - .1) : null,
                    child: const Text('A−')),
                Expanded(
                    child: LinearProgressIndicator(
                        value: (escala - .85) / .75,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6))),
                TextButton(
                    onPressed: escala < 1.6 ? () => ajustar(escala + .1) : null,
                    child: const Text('A+'))
              ]),
              Text('Ahora: ${(escala * 100).round()} %')
            ])),
        Padding(
            padding: const EdgeInsets.all(14),
            child: DropdownButtonFormField<TamanoLetra>(
                initialValue: p.tamanoLetra,
                decoration: const InputDecoration(labelText: 'Tamaño en vivo'),
                items: [
                  for (final t in TamanoLetra.values)
                    DropdownMenuItem(value: t, child: Text(t.etiqueta))
                ],
                onChanged: (t) {
                  if (t != null) p.cambiarTamanoLetra(t);
                })),
      ]),
      CajaPerfil(Column(children: [
        SwitchListTile(
            title: const Text('Mostrar acordes'),
            value: p.mostrarAcordes,
            onChanged: p.cambiarMostrarAcordes),
        const Divider(height: 1),
        SwitchListTile(
            title: const Text('Pantalla encendida en vivo'),
            value: p.mantenerPantallaEncendida,
            onChanged: p.cambiarMantenerPantallaEncendida)
      ]))
    ]);
  }
}
