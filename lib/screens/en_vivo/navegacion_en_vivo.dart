part of 'vista_en_vivo_screen.dart';

Widget _circulo(IconData icono, VoidCallback? onTap, double tamano, {bool principal = false}) {
  final activo = onTap != null;
  return Material(
      color: principal && activo ? AppTheme.acento : const Color(0xff242a35),
      shape: const CircleBorder(),
      elevation: principal && activo ? 6 : 0,
      shadowColor: AppTheme.acento.withValues(alpha: .6),
      child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
              width: tamano,
              height: tamano,
              child: Icon(icono,
                  color: activo ? Colors.white : _muted, size: principal ? 28 : 22))));
}

Widget _pastillaBoton(String texto, IconData icono, VoidCallback? onTap) => Material(
    color: const Color(0xff242a35),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icono, size: 18, color: onTap == null ? _muted : Colors.white),
              const SizedBox(height: 2),
              Text(texto,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: onTap == null ? _muted : Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)
            ]))));

Widget _pastilla(String texto, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration:
        BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
    child: Text(texto,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)));

class _Controles extends StatelessWidget {
  const _Controles(
      {required this.s, required this.acordes, required this.onAcordes, required this.onTamano});
  final SesionEnVivo s;
  final bool acordes;
  final VoidCallback onAcordes;
  final void Function(BuildContext) onTamano;
  @override
  Widget build(BuildContext context) {
    final decoracion = BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .3), blurRadius: 16, offset: const Offset(0, -4))]);
    if (!s.dirige) {
      return Container(
          decoration: decoracion,
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 14),
          child: Row(children: [
            Expanded(flex: 3, child: _pastilla('Siguiendo a ${s.lider}', _verde)),
            const SizedBox(width: 8),
            if (s.puedeAcordes)
              Expanded(
                  flex: 2,
                  child: TextButton(
                      onPressed: onAcordes,
                      child: Text(acordes ? 'Ver solo letra' : 'Ver acordes',
                          maxLines: 1, overflow: TextOverflow.ellipsis)))
            else
              const Expanded(
                  flex: 2,
                  child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('Entraste como Cantante · solo letra',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: _muted)))),
            IconButton(
                tooltip: 'Tamaño de letra',
                onPressed: () => onTamano(context),
                icon: const Icon(Icons.text_fields, color: _muted))
          ]));
    }
    final i = s.indice, p = s.actual!, n = siguiente(s.pasos, i);
    return Container(
        decoration: decoracion,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
        child: Row(children: [
          _circulo(Icons.skip_previous_rounded, i == 0 ? null : () => s.ir(i - 1), 52),
          const SizedBox(width: 8),
          Expanded(child: _pastillaBoton('Repetir ${p.etiqueta}', Icons.repeat_rounded, s.repetir)),
          const SizedBox(width: 8),
          Expanded(
              child: _pastillaBoton(
                  'Ir a…',
                  Icons.list_rounded,
                  () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      backgroundColor: const Color(0xff141720),
                      builder: (_) => _Arbol(s: s)))),
          const SizedBox(width: 8),
          _circulo(Icons.skip_next_rounded, n == null ? null : () => s.ir(i + 1), 60, principal: true)
        ]));
  }
}

/// Cada fila apunta al comienzo de su tramo, incluidas las vueltas de un coro.
class _Arbol extends StatelessWidget {
  const _Arbol({required this.s});
  final SesionEnVivo s;
  @override
  Widget build(BuildContext context) {
    final pasos = s.pasos;
    void saltar(int i) {
      s.ir(i);
      Navigator.pop(context);
    }

    Widget nodo(String texto, int inicio, int fin, int nivel, {String? tono}) {
      final actual = s.indice >= inicio && s.indice <= fin;
      final hecho = fin < s.indice;
      final p = pasos[s.indice];
      final fila = ListTile(
          contentPadding: EdgeInsets.only(left: 12 + 16.0 * nivel, right: 12),
          selected: actual,
          selectedColor: _azul,
          selectedTileColor: const Color(0xff1e2a44),
          textColor: hecho ? _muted : Colors.white,
          title: Text('${hecho ? '✓ ' : '› '}$texto',
              style: TextStyle(
                  fontSize: 14, fontWeight: nivel == 0 ? FontWeight.w800 : FontWeight.w500)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (actual && nivel == 0) ...[
              const EcualizadorAnimado(barras: 3, alto: 14, color: _azul),
              const SizedBox(width: 8)
            ],
            if (tono != null)
              Text(tono, style: const TextStyle(color: _azul, fontWeight: FontWeight.bold))
          ]),
          subtitle: actual ? Text('ahora · ${p.vuelta}/${p.vueltasTotales}') : null,
          onTap: () => saltar(inicio));
      return actual && nivel == 0
          ? Container(
              decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: AppTheme.acento, width: 3))),
              child: fila)
          : fila;
    }

    List<Widget> contenido(BloqueSetlist bloque) {
      final filas = <Widget>[];
      for (final (i, e) in s.entradas.indexed) {
        if (e.bloqueId != bloque.id) continue;
        final inicio = pasos.indexWhere((p) => p.entradaIndice == i);
        if (inicio < 0) continue;
        final fin = pasos.lastIndexWhere((p) => p.entradaIndice == i);
        final primero = pasos[inicio];
        filas.add(nodo('${i + 1} · ${primero.tituloCancion}', inicio, fin, 0, tono: primero.tono));
        for (var j = inicio; j <= fin; j++) {
          final p = pasos[j];
          if (p.parteIndice != null && (j == inicio || !pasos[j - 1].mismaParte(p))) {
            filas.add(nodo(
                '${p.parteIndice! + 1} · ${p.titulo}', j, pasos.lastIndexWhere(p.mismaParte), 1,
                tono: p.tono));
          }
          if (p.vuelta == 1) {
            filas.add(nodo(
                p.vueltasTotales == 1 ? p.etiqueta : '${p.etiqueta} ×${p.vueltasTotales}',
                j,
                j + p.vueltasTotales - 1,
                p.parteIndice == null ? 1 : 2));
          }
        }
        if (e.enganchadaConSiguiente) {
          filas.add(const Padding(
              padding: EdgeInsets.only(left: 28),
              child: Text('🔗 sin pausa', style: TextStyle(color: _ambar))));
        }
      }
      return filas;
    }

    return FractionallySizedBox(
        heightFactor: .85,
        child: SafeArea(
            child: Column(children: [
          const ListTile(
              title: Text('Ir a…', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              trailing: Text('Todos te siguen', style: TextStyle(color: _verde))),
          Expanded(
              child: ListView(children: [
            for (final b in s.actividad!.bloquesOrdenados)
              if (pasos.any((p) => p.bloqueId == b.id))
                ExpansionTile(
                    initiallyExpanded: b.id == s.actual!.bloqueId,
                    title: Text('● ${b.nombre.toUpperCase()}',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800, color: _color(b, s))),
                    leading: IconButton(
                        tooltip: 'Ir al inicio de ${b.nombre}',
                        onPressed: () => saltar(pasos.indexWhere((p) => p.bloqueId == b.id)),
                        icon: const Icon(Icons.play_arrow)),
                    children: contenido(b))
          ]))
        ])));
  }
}
