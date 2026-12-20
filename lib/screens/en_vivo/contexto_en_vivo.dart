part of 'vista_en_vivo_screen.dart';

Color _color(BloqueSetlist b, SesionEnVivo s) {
  final color = b.color != null
      ? Color(b.color!).withValues(alpha: 1)
      : b.ritmoIds.isEmpty
          ? _azul
          : colorDeGenero(s.ritmos, b.ritmoIds.first);
  return color.computeLuminance() < .32 ? Color.lerp(color, Colors.white, .62)! : color;
}

Widget _chip(String texto, {bool solido = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
        color: solido ? Colors.white : Colors.white.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(20)),
    child: Text(texto,
        style: TextStyle(
            color: solido ? AppTheme.acento : Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12)));

/// Barra de avance por bloques: un segmento por bloque, sólido el actual
/// y los demás al 35 % — reemplaza, en el encabezado compacto, a la
/// franja completa que usa la entrada al servicio.
class _BarraBloques extends StatelessWidget {
  const _BarraBloques({required this.s});
  final SesionEnVivo s;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final bloque in s.actividad!.bloquesOrdenados)
          if (s.pasos.any((x) => x.bloqueId == bloque.id))
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            color: _color(bloque, s)
                                .withValues(alpha: bloque.id == s.actual!.bloqueId ? 1 : .35)))))
      ]);
}

class _EncabezadoCompacto extends StatelessWidget {
  const _EncabezadoCompacto({required this.s, required this.onSalir});
  final SesionEnVivo s;
  final VoidCallback onSalir;
  @override
  Widget build(BuildContext context) {
    final p = s.actual!, e = s.entradas[p.entradaIndice];
    final b = s.actividad!.bloquesOrdenados.firstWhere((b) => b.id == p.bloqueId);
    final grupo = s.entradas.where((x) => x.bloqueId == p.bloqueId).toList();
    final numeroEnBloque =
        s.entradas.take(p.entradaIndice + 1).where((x) => x.bloqueId == p.bloqueId).length;
    final turno = e.cantanteId == s.yo.id;
    final bpm = s.canciones[p.cancionId]?.bpm;
    final anterior = s.indice > 0 ? s.pasos[s.indice - 1] : null;
    final tonoChip =
        anterior != null && anterior.tono != p.tono ? '${anterior.tono} → ${p.tono}' : 'Tono ${p.tono}';
    return FranjaOndas(
        alto: 226,
        radioInferior: 24,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 4),
          Row(children: [
            IconButton(
                onPressed: onSalir,
                icon: const Icon(Icons.close, color: Colors.white),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32)),
            Expanded(
                child: Text(s.dirige ? 'DIRIGIENDO · ${s.conectados} conectados' : 'SIGUIENDO A ${s.lider}',
                    style: _rotulo.copyWith(color: Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis)),
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(20)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  PuntoEnVivo(tamano: 7),
                  SizedBox(width: 5),
                  Text('En vivo',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))
                ]))
          ]),
          if (s.sinConexion)
            const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text('Sin conexión con el equipo',
                    style: TextStyle(color: Color(0xFFF2B65A), fontSize: 11))),
          const SizedBox(height: 10),
          _BarraBloques(s: s),
          const SizedBox(height: 6),
          Text('${b.nombre.toUpperCase()} · $numeroEnBloque DE ${grupo.length}',
              style: _rotulo.copyWith(color: FranjaOndas.textoSecundario)),
          const SizedBox(height: 8),
          Text(p.titulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            _chip(turno ? 'TE TOCA' : 'Canta ${turno ? s.yo.nombre : s.nombre(e.cantanteId)}',
                solido: turno),
            _chip(tonoChip),
            if (bpm != null) _chip('$bpm BPM')
          ])
        ]));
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
                        child: Text(
                            'NOTAS DEL EQUIPO${widget.notas.length > 1 ? ' (${widget.notas.length})' : ''}',
                            style: _rotulo.copyWith(color: _ambar))),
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
