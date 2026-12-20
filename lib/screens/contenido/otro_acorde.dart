import 'package:flutter/material.dart';
import '../../services/chordpro/acorde.dart';
import '../../services/chordpro/paleta_acordes.dart';
import '../../widgets/hoja_tono.dart';
import 'controles_alabanza.dart';

class OtroAcorde extends StatefulWidget {
  const OtroAcorde(this.inicial, {super.key});
  final String inicial;
  @override
  State<OtroAcorde> createState() => _OtroAcordeState();
}

class _OtroAcordeState extends State<OtroAcorde> {
  late final inicial = Acorde.parse(widget.inicial);
  late String nota = inicial.nota,
      tipo = inicial.sufijo,
      bajo = inicial.bajo ?? '';
  late final campo = TextEditingController(text: widget.inicial);
  @override
  void dispose() {
    campo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texto = campo.text.trim();
    final a = Acorde.parse(texto);
    final valido = a.reconocido &&
        RegExp(r'^(?:[A-G]|Do|Re|Mi|Fa|Sol|La|Si)[#b]?(?:maj|min|m|M|add|dim|aug|sus|alt|no|[0-9+#b()°-])*(?:/(?:[A-G]|Do|Re|Mi|Fa|Sol|La|Si)[#b]?)?$',
                caseSensitive: false)
            .hasMatch(texto);
    Widget opciones(String titulo, List<String> lista, String valor,
            ValueChanged<String> cambiar) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          Wrap(children: [
            for (final v in lista)
              ficha(
                  v.isEmpty ? (titulo == 'Tipo' ? 'Mayor' : '—') : v,
                  valor == v,
                  () => setState(() {
                        cambiar(v);
                        campo.text =
                            '$nota$tipo${bajo.isEmpty ? "" : "/$bajo"}';
                      }))
          ])
        ]);
    return SafeArea(
        child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                      decoration: BoxDecoration(
                          gradient: degradadoTono,
                          borderRadius: BorderRadius.circular(18)),
                      padding: const EdgeInsets.all(14),
                      child: Text(texto,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w800))),
                  opciones('Nota', tonos, nota, (v) => nota = v),
                  opciones(
                      'Tipo',
                      [
                        '',
                        'm',
                        '7',
                        'm7',
                        'maj7',
                        'sus2',
                        'sus4',
                        'add9',
                        'dim',
                        'aug'
                      ],
                      tipo,
                      (v) => tipo = v),
                  opciones(
                      'Bajo opcional', ['', ...tonos], bajo, (v) => bajo = v),
                  TextField(
                      controller: campo,
                      onChanged: (v) => setState(() {
                            final valor = Acorde.parse(v);
                            if (valor.reconocido) {
                              nota = valor.nota;
                              tipo = valor.sufijo;
                              bajo = valor.bajo ?? '';
                            }
                          }),
                      decoration: InputDecoration(
                          labelText: 'o escríbelo',
                          errorText: valido ? null : 'Revisa el acorde',
                          helperText: valido ? '✓ válido' : null,
                          helperStyle: const TextStyle(color: Colors.green))),
                  Row(children: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancelar')),
                    Expanded(
                        child: FilledButton(
                            onPressed: valido
                                ? () => Navigator.pop(context, a.toString())
                                : null,
                            child: Text('Usar $texto')))
                  ])
                ])));
  }
}
