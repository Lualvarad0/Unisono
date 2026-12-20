import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/chordpro/chordpro_modelo.dart';
import '../../services/chordpro/pegar_cancion.dart';
import '../../services/chordpro/paleta_acordes.dart';
import '../../services/chordpro/linea_editable.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/linea_chordpro_widget.dart';

class PreviaEditor extends StatelessWidget {
  const PreviaEditor(this.cancion, {super.key, this.musico = true});
  final CancionChordPro cancion;
  final bool musico;
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Widget mostrar(LineaChordPro l) {
      if (!l.esProgresion) {
        return LineaChordProWidget(linea: l, mostrarAcordes: musico);
      }
      if (!musico) return const SizedBox.shrink();
      final editable = LineaEditable.desde(l);
      if (!editable.soloAcordes) return LineaChordProWidget(linea: l);
      return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in editable.compases)
              Container(
                  decoration: BoxDecoration(
                      color: tema.brightness == Brightness.dark
                          ? AppTheme.fichaAcordeOscuro
                          : const Color(0xffeaf0fd),
                      borderRadius: BorderRadius.circular(10)),
                  padding:
                      const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                  child: Text(c.join('  '),
                      style: TextStyle(
                          color: AppTheme.colorAcorde(tema.brightness),
                          fontWeight: FontWeight.w800))),
            if (editable.repeticiones > 1)
              Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: const Color(0xfffff1e3),
                      borderRadius: BorderRadius.circular(10)),
                  child: Text('×${editable.repeticiones}',
                      style: const TextStyle(color: Color(0xff8f4a0a))))
          ]));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, s) in cancion.secciones.indexed) ...[
        const SizedBox(height: 14),
        if (s.parte != null &&
            (i == 0 || cancion.secciones[i - 1].parte != s.parte))
          Text(s.parte!, style: tema.textTheme.titleLarge),
        Text(
            [s.etiqueta, if (s.tonoBase != null) 'Tono ${s.tonoBase}']
                .join(' · '),
            style: tema.textTheme.titleMedium),
        for (final l in s.lineas) mostrar(l)
      ]
    ]);
  }
}

typedef Pegado = ({CancionChordPro cancion, String? tono});

class PegarLetra extends StatefulWidget {
  const PegarLetra(this.tono, {super.key});
  final String tono;
  @override
  State<PegarLetra> createState() => _PegarLetraState();
}

class _PegarLetraState extends State<PegarLetra> {
  final campo = TextEditingController();
  bool usar = false;
  @override
  void dispose() {
    campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cancion = pegarCancion(campo.text);
    final secciones = cancion.secciones;
    final notas = [
      for (final s in secciones)
        for (final l in s.lineas)
          for (final a in l.segmentos)
            if (a.acorde != null) a.acorde.toString()
    ];
    final tono = detectarTono(notas);
    final sugerir = tono != null && tono != widget.tono;
    return Scaffold(
        appBar: AppBar(title: const Text('Pegar canción')),
        body: SafeArea(
            child: Column(children: [
          Expanded(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                            'Cópiala de WhatsApp, Word o cualquier página y pégala aquí, tal como está.'),
                        const SizedBox(height: 12),
                        TextField(
                            controller: campo,
                            minLines: 6,
                            maxLines: 12,
                            style: const TextStyle(fontFamily: 'monospace'),
                            decoration: const InputDecoration(
                                border: OutlineInputBorder()),
                            onChanged: (_) => setState(() => usar = false)),
                        TextButton.icon(
                            icon: const Icon(Icons.content_paste),
                            onPressed: () async {
                              final datos =
                                  await Clipboard.getData(Clipboard.kTextPlain);
                              if (mounted && datos?.text != null) {
                                setState(() {
                                  campo.text = datos!.text!;
                                  usar = false;
                                });
                              }
                            },
                            label: const Text('Pegar desde el portapapeles')),
                        if (secciones.isNotEmpty) ...[
                          Text(
                              'Entendido: ${secciones.length} ${secciones.length == 1 ? "sección" : "secciones"} (${secciones.map((s) => s.etiqueta).join(", ")}) · ${notas.length} acordes${tono == null ? "" : " · tono probable $tono"}',
                              style: TextStyle(
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.greenAccent
                                      : Colors.green.shade800)),
                          if (sugerir)
                            CheckboxListTile(
                                title: Text('Usar $tono como tono'),
                                value: usar,
                                onChanged: (v) => setState(() => usar = v!)),
                          Text('Así quedará',
                              style: Theme.of(context).textTheme.titleLarge),
                          PreviaEditor(cancion)
                        ]
                      ]))),
          Row(children: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            Expanded(
                child: FilledButton(
                    onPressed: secciones.isEmpty
                        ? null
                        : () => Navigator.pop(context, (
                              cancion: cancion,
                              tono: usar && sugerir ? tono : null
                            )),
                    child: const Text('Usar esta letra')))
          ])
        ])));
  }
}
