part of 'vista_en_vivo_screen.dart';

Color _color(BloqueSetlist b, SesionEnVivo s) {
  final color = b.color != null
      ? Color(b.color!).withValues(alpha: 1)
      : b.ritmoIds.isEmpty
          ? _azul
          : colorDeGenero(s.ritmos, b.ritmoIds.first);
  return color.computeLuminance() < .32 ? Color.lerp(color, Colors.white, .62)! : color;
}

Widget _pildora(String texto, Color color, {double tamano = 12}) => Container(
    decoration:
        BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(9)),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child:
        Text(texto, style: TextStyle(color: color, fontSize: tamano, fontWeight: FontWeight.w800)));

class _Contexto extends StatelessWidget {
  const _Contexto({super.key, required this.s, required this.compacto});
  final SesionEnVivo s;
  final bool compacto;
  @override
  Widget build(BuildContext context) {
    final p = s.actual!, e = s.entradas[p.entradaIndice];
    final b = s.actividad!.bloquesOrdenados.firstWhere((b) => b.id == p.bloqueId);
    final grupo = s.entradas.where((e) => e.bloqueId == p.bloqueId).toList();
    final numeroEnBloque =
        s.entradas.take(p.entradaIndice + 1).where((e) => e.bloqueId == p.bloqueId).length;
    final partes = s.pasos
        .where((otro) => otro.entradaIndice == p.entradaIndice && otro.parteIndice != null)
        .map((p) => p.parteIndice)
        .toSet();
    final esMedley = p.parteIndice != null;
    final turno = e.cantanteId == s.yo.id;
    final bpm = s.canciones[p.cancionId]?.bpm;
    final siguiente = s.entradas.elementAtOrNull(p.entradaIndice + 1);
    final contexto = esMedley
        ? 'Canción ${p.parteIndice! + 1} de ${partes.length} del medley'
        : '${b.nombre.toLowerCase().startsWith('cumbia') ? 'Cumbia' : 'Alabanza'} $numeroEnBloque de ${grupo.length}';
    final aviso = e.enganchadaConSiguiente && siguiente != null
        ? 'Sigue sin pausa: ${s.canciones[siguiente.cancionId]?.titulo ?? ''}'
        : null;
    final notas = s.notas.where((n) => n.cancionId == p.cancionId).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
          label:
              'Bloque ${b.nombre}, alabanza ${p.entradaIndice + 1} de ${s.entradas.length}, $contexto',
          excludeSemantics: true,
          child: Row(children: [
            for (final bloque in s.actividad!.bloquesOrdenados)
              if (s.pasos.any((x) => x.bloqueId == bloque.id))
                Expanded(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: _Tramo(bloque: bloque, s: s)))
          ])),
      const SizedBox(height: 6),
      Row(children: [
        Flexible(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _pildora(
                    '● ${b.nombre.toUpperCase()}${grupo.any((e) => e.enganchadaConSiguiente) ? ' · ENGANCHADAS' : ''}',
                    _color(b, s)))),
        const SizedBox(width: 8),
        Flexible(child: Text(contexto, style: const TextStyle(fontSize: 11, color: _muted)))
      ]),
      Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: EdgeInsets.all(compacto ? 8 : 12),
          decoration: BoxDecoration(
              color: const Color(0xff1c2029), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (esMedley || aviso != null)
              Text([if (esMedley) p.tituloCancion, if (aviso != null) aviso].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: aviso == null ? _muted : _ambar, fontSize: 12)),
            Text(p.titulo,
                style: TextStyle(
                    fontSize: compacto ? 22 : 26,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: Colors.white),
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 5),
            Row(children: [
              const Icon(Icons.mic_none, size: 17, color: _muted),
              Expanded(
                  child: Text(turno ? s.yo.nombre : s.nombre(e.cantanteId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13))),
              if (turno) _pildora('TE TOCA', _verde, tamano: 10),
              Flexible(
                  flex: 2,
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(children: [
                        _pildora('Tono ${p.tono}', _azul, tamano: 17),
                        if (bpm != null) _pildora('$bpm bpm', _muted)
                      ])))
            ])
          ])),
      if (notas.isNotEmpty)
        _NotasEquipo(
            key: ValueKey((p.entradaIndice, compacto)), notas: notas, s: s, compacto: compacto)
    ]);
  }
}

class _Tramo extends StatelessWidget {
  const _Tramo({required this.bloque, required this.s});
  final BloqueSetlist bloque;
  final SesionEnVivo s;
  @override
  Widget build(BuildContext context) {
    final color = _color(bloque, s);
    final partes = <PasoEnVivo>[];
    for (final p in s.pasos.where((x) => x.bloqueId == bloque.id)) {
      if (partes.isEmpty || !partes.last.mismaParte(p)) partes.add(p);
    }
    final actual = s.actual!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(bloque.nombre,
              style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w800))),
      Row(children: [
        for (final (i, p) in partes.indexed) ...[
          Expanded(
              child: Container(
                  height: actual.mismaParte(p) ? 7 : 5,
                  margin: const EdgeInsets.only(right: 2),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: actual.mismaParte(p)
                          ? Color.lerp(color, Colors.white, .5)
                          : s.pasos.indexOf(p) < s.indice
                              ? color
                              : Colors.white24))),
          if (s.entradas[p.entradaIndice].enganchadaConSiguiente &&
              partes.elementAtOrNull(i + 1)?.entradaIndice != p.entradaIndice)
            const Icon(Icons.link, size: 13, color: _ambar)
        ]
      ])
    ]);
  }
}

class _NotasEquipo extends StatefulWidget {
  const _NotasEquipo({super.key, required this.notas, required this.s, required this.compacto});
  final List<Nota> notas;
  final SesionEnVivo s;
  final bool compacto;
  @override
  State<_NotasEquipo> createState() => _NotasEquipoState();
}

class _NotasEquipoState extends State<_NotasEquipo> {
  late bool plegado =
      widget.compacto || context.read<PreferenciasService>().notasPlegadas(widget.s.usuario);
  bool todas = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    bool actual(Nota n) => n.seccionEtiqueta == s.actual!.etiqueta;
    final orden = [...widget.notas.where(actual), ...widget.notas.where((n) => !actual(n))];
    return Container(
        decoration: BoxDecoration(color: _fondoNota, borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
              onTap: () {
                setState(() => plegado = !plegado);
                context.read<PreferenciasService>().plegarNotas(s.usuario, plegado);
              },
              child: SizedBox(
                  height: 44,
                  child: Row(children: [
                    Expanded(
                        child: Text('NOTAS DEL EQUIPO', style: _rotulo.copyWith(color: _ambar))),
                    Icon(plegado ? Icons.expand_more : Icons.expand_less, color: _ambar)
                  ]))),
          if (!plegado) ...[
            for (final nota in orden.take(todas ? orden.length : 2))
              Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• ${nota.texto} — ${s.nombre(nota.autorUid)}',
                      style: TextStyle(
                          fontSize: 14,
                          color: _ambar,
                          fontWeight: actual(nota) ? FontWeight.w800 : FontWeight.normal))),
            if (orden.length > 2)
              TextButton(
                  onPressed: () => setState(() => todas = !todas),
                  child: Text(todas ? 'Ver menos' : 'Ver ${orden.length - 2} más',
                      style: const TextStyle(color: _ambar)))
          ]
        ]));
  }
}
