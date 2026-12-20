part of 'vista_en_vivo_screen.dart';

class _Controles extends StatelessWidget {
  const _Controles({required this.s});
  final SesionEnVivo s;
  @override
  Widget build(BuildContext context) {
    final i = s.indice, p = s.actual!, n = siguiente(s.pasos, i);
    final texto = n == null
        ? 'Fin'
        : p.mismaParte(n)
            ? n.etiquetaVuelta
            : n.titulo;
    Widget boton(String etiqueta, IconData icono, VoidCallback? accion,
            {bool principal = false, int flex = 2}) =>
        Expanded(
            flex: flex,
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Material(
                    color: principal && accion != null ? AppTheme.acento : const Color(0xff242a35),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                        onTap: accion,
                        child: SizedBox(
                            height: 60,
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(icono,
                                  size: principal ? 26 : 20,
                                  color: accion == null ? _muted : Colors.white),
                              if (etiqueta.isNotEmpty)
                                Text(etiqueta,
                                    style:
                                        const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis)
                            ]))))));
    return Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
        child: Row(children: [
          boton('Anterior', Icons.skip_previous_rounded, i == 0 ? null : () => s.ir(i - 1)),
          boton('Repetir ${p.etiqueta}', Icons.repeat_rounded, s.repetir, flex: 3),
          boton(
              'Ir a…',
              Icons.list_rounded,
              () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: const Color(0xff141720),
                  builder: (_) => _Arbol(s: s))),
          boton(texto, Icons.skip_next_rounded, n == null ? null : () => s.ir(i + 1),
              principal: true, flex: 4)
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
      return ListTile(
          contentPadding: EdgeInsets.only(left: 12 + 16.0 * nivel, right: 12),
          selected: actual,
          selectedColor: _azul,
          selectedTileColor: const Color(0xff1e2a44),
          textColor: hecho ? _muted : Colors.white,
          title: Text('${hecho ? '✓ ' : '› '}$texto',
              style: TextStyle(
                  fontSize: 14, fontWeight: nivel == 0 ? FontWeight.w800 : FontWeight.w500)),
          trailing: tono == null
              ? null
              : Text(tono, style: const TextStyle(color: _azul, fontWeight: FontWeight.bold)),
          subtitle: actual ? Text('ahora · ${p.vuelta}/${p.vueltasTotales}') : null,
          onTap: () => saltar(inicio));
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
          filas.add(const Text('🔗 sin pausa', style: TextStyle(color: _ambar)));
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
