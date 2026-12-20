import 'package:flutter_test/flutter_test.dart';
import 'package:app_alabanzas/models/actividad.dart';
import 'package:app_alabanzas/models/bloque_setlist.dart';

void main() {
  test('Bloque con filtros y color', () {
    const b =
        BloqueSetlist(id: 'x', nombre: 'Inicio', ritmoIds: ['r'], orden: 2, color: 0xff112233);
    expect(BloqueSetlist.fromMap(b.toMap()), b);
  });
  test('Actividad anterior conserva el orden y escribe el bloque al guardar', () {
    final vieja = Actividad.fromMap('v', const {
      'setlist': [
        {'cancionId': '2', 'orden': 1},
        {'cancionId': '1', 'orden': 0}
      ]
    });
    expect(vieja.bloques.single.nombre, 'Setlist');
    expect(vieja.setlist.map((x) => x.cancionId), ['1', '2']);
    expect(vieja.setlist.first.enganchadaConSiguiente, isFalse);
    expect(Actividad.fromMap('v', vieja.toMap()), vieja);
  });
}
