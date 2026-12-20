import 'package:flutter/material.dart';
import '../services/chordpro/paleta_acordes.dart';
import '../core/theme/app_theme.dart';

const degradadoTono =
    LinearGradient(colors: [Color(0xff163fa8), Color(0xff2f6fed)]);
Future<String?> mostrarHojaTono(BuildContext context, String inicial) =>
    showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (_) => HojaTono(inicial: inicial));

class HojaTono extends StatefulWidget {
  const HojaTono({super.key, required this.inicial});
  final String inicial;
  @override
  State<HojaTono> createState() => _HojaTonoState();
}

class _HojaTonoState extends State<HojaTono> {
  late String tono = widget.inicial;
  @override
  Widget build(BuildContext context) {
    final menor = tono.endsWith('m'), tema = Theme.of(context);
    final m = menor ? tono : relativo(tono),
        mayor = menor ? relativo(tono) : tono;
    final grados = menor
        ? ['i', 'III', 'iv', 'v', 'V', 'VI', 'VII']
        : ['I', 'ii', 'iii', 'IV', 'V', 'vi'];
    final acordes = acordesDiatonicos(tono);
    final notas = menor ? menores : tonos;
    Widget ficha(String t, String subtitulo,
        {bool elegido = false, bool naranja = false}) {
      final color = elegido
          ? Colors.white
          : naranja
              ? const Color(0xff8f4a0a)
              : AppTheme.colorAcorde(tema.brightness);
      return Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: elegido ? degradadoTono : null,
              color: naranja
                  ? const Color(0xfffff1e3)
                  : tema.colorScheme.surfaceContainerHighest),
          child: FittedBox(
              child: Column(children: [
            Text(t,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w800, fontSize: 17)),
            Text(subtitulo, style: TextStyle(color: color, fontSize: 11))
          ])));
    }

    return SafeArea(
        top: false,
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: SingleChildScrollView(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                    Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('Tono de la alabanza',
                                style: tema.textTheme.titleLarge),
                            Text('Elegido: ${nombreTono(tono)} ($tono)',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold))
                          ])),
                      Container(
                          width: 74,
                          height: 68,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              gradient: degradadoTono,
                              borderRadius: BorderRadius.circular(16)),
                          child: FittedBox(
                              child: Text(tono,
                                  style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white))))
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      for (final modo in [false, true])
                        Expanded(
                            child: TextButton(
                                style: TextButton.styleFrom(
                                    backgroundColor: modo == menor
                                        ? tema.colorScheme.primaryContainer
                                        : null),
                                onPressed: () {
                                  if (modo != menor) {
                                    setState(() => tono = relativo(tono));
                                  }
                                },
                                child: Column(children: [
                                  Text(modo ? 'Menor' : 'Mayor'),
                                  FittedBox(
                                      child: Text(
                                          modo
                                              ? 'íntimo, oscuro'
                                              : 'alegre, brillante',
                                          style: const TextStyle(fontSize: 12)))
                                ])))
                    ]),
                    for (var fila = 0; fila < 3; fila++)
                      Row(children: [
                        for (final t in notas.skip(fila * 4).take(4))
                          Expanded(
                              child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: InkWell(
                                      onTap: () => setState(() => tono = t),
                                      child: ficha(t, 'de ${relativo(t)}',
                                          elegido: indiceTono(t) ==
                                              indiceTono(tono)))))
                      ]),
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                            '$m y $mayor son relativos: usan casi los mismos acordes. Si la canción empieza y termina en $m, es menor; si lo hace en $mayor, es mayor.')),
                    Text('ACORDES DE $tono EN LA PALETA',
                        style: tema.textTheme.labelLarge),
                    Row(children: [
                      for (final (i, a) in acordes.indexed)
                        Expanded(
                            child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: ficha(a, grados[i],
                                    naranja: menor && i == 4)))
                    ]),
                    if (menor)
                      Text(
                          '${acordes[4]} mayor (y ${acordes[4]}7) va incluido: en tono menor casi siempre se usa para volver a $tono.'),
                  ]))),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancelar'))),
                Expanded(
                    child: FilledButton(
                        onPressed: () => Navigator.pop(context, tono),
                        child: Text('Usar $tono')))
              ])
            ])));
  }
}
