import '../../models/actividad.dart';
import '../../models/bloque_setlist.dart';
import '../../models/setlist_entry.dart';
import 'actividad_utils.dart';

/// Estado local del formulario. Un enganche une a dos vecinos concretos,
/// por lo que nunca se hereda al insertar otra canción entre ellos.
class BorradorSetlist {
  BorradorSetlist(Iterable<BloqueSetlist> origen, Iterable<SetlistEntry> canciones)
      : bloques = origen.toList() {
    for (final b in bloques) {
      filas[b.id] = canciones.where((e) => e.bloqueId == b.id).toList()
        ..sort((a, b) => a.orden.compareTo(b.orden));
    }
  }
  factory BorradorSetlist.desde(Actividad actividad) =>
      BorradorSetlist(actividad.bloquesOrdenados, ordenPlano(actividad));
  final List<BloqueSetlist> bloques;
  final filas = <String, List<SetlistEntry>>{};
  List<BloqueSetlist> get ordenados => [for (final (i, b) in bloques.indexed) b.copyWith(orden: i)];
  List<SetlistEntry> get entradas => [
        for (final b in bloques)
          for (final (i, e) in filas[b.id]!.indexed)
            e.copyWith(
                bloqueId: b.id,
                orden: i,
                enganchadaConSiguiente: i + 1 < filas[b.id]!.length && e.enganchadaConSiguiente)
      ];
  BorradorSetlist copia() => BorradorSetlist(ordenados, entradas);
  void ordenar(int de, int a) => bloques.insert(a, bloques.removeAt(de));
  void agregar(BloqueSetlist b) {
    bloques.add(b);
    filas[b.id] = [];
  }

  void aplicar(PlantillaSetlist plantilla) {
    final ocupados = bloques.where((b) => filas[b.id]!.isNotEmpty).toList();
    filas.removeWhere((_, grupo) => grupo.isEmpty);
    bloques.clear();
    for (final b in plantilla.bloques) {
      final i = ocupados.indexWhere((otro) => otro.nombre.toLowerCase() == b.nombre.toLowerCase());
      if (i < 0) {
        agregar(b.copyWith(id: BloqueSetlist.nuevoId()));
      } else {
        bloques.add(ocupados.removeAt(i));
      }
    }
    bloques.addAll(ocupados);
  }

  void quitarBloque(BloqueSetlist b, {String? destino}) {
    final grupo = filas.remove(b.id)!;
    bloques.remove(b);
    if (destino != null) filas[destino]!.addAll(grupo.map((e) => e.copyWith(bloqueId: destino)));
  }

  void enganchar(String id, int i) {
    final grupo = filas[id]!;
    if (i + 1 < grupo.length) {
      grupo[i] = grupo[i].copyWith(enganchadaConSiguiente: !grupo[i].enganchadaConSiguiente);
    }
  }

  /// Sin destino se quita la entrada. El índice de destino se refiere
  /// a la lista después de retirar la fila de origen.
  List<String> mover(String origen, int indice, {String? destino, int? posicion}) {
    final grupo = filas[origen]!;
    if (origen == destino && indice == posicion) return [];
    final sueltas = <String>[];
    void cortar(List<SetlistEntry> lista, int i, String vecina) {
      if (i >= 0 && lista[i].enganchadaConSiguiente) {
        sueltas.add(vecina);
        lista[i] = lista[i].copyWith(enganchadaConSiguiente: false);
      }
    }

    if (indice > 0) cortar(grupo, indice - 1, grupo[indice - 1].cancionId);
    if (indice + 1 < grupo.length) cortar(grupo, indice, grupo[indice + 1].cancionId);
    final entrada = grupo.removeAt(indice);
    if (destino != null) {
      final lista = filas[destino]!;
      final i = posicion ?? lista.length;
      if (i > 0 && i < lista.length) cortar(lista, i - 1, lista[i].cancionId);
      lista.insert(i, entrada.copyWith(bloqueId: destino, enganchadaConSiguiente: false));
    }
    return sueltas;
  }
}
