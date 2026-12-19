import 'dart:math';
import 'package:equatable/equatable.dart';
import '../core/firestore/model_converter.dart';

/// Los bloques se guardan dentro de cada actividad. Una plantilla copia
/// la estructura y los filtros, nunca las canciones.
class BloqueSetlist extends Equatable {
  const BloqueSetlist(
      {required this.id,
      required this.nombre,
      required this.orden,
      this.ritmoIds = const [],
      this.color});
  final String id, nombre;
  final int orden;
  final List<String> ritmoIds;
  final int? color;

  /// UUID v4 generado localmente para poder editar sin conexión.
  static String nuevoId() {
    final azar = Random.secure();
    final bytes = List.generate(16, (_) => azar.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    return [
      hex.substring(0, 8),
      hex.substring(8, 12),
      hex.substring(12, 16),
      hex.substring(16, 20),
      hex.substring(20)
    ].join('-');
  }

  factory BloqueSetlist.fromMap(Map<String, dynamic> m) => BloqueSetlist(
      id: m['id'] as String,
      nombre: m['nombre'] as String,
      orden: (m['orden'] as num).toInt(),
      ritmoIds: List<String>.from(m['ritmoIds'] ?? []),
      color: (m['color'] as num?)?.toInt());
  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'orden': orden,
        'ritmoIds': ritmoIds,
        if (color != null) 'color': color
      };
  BloqueSetlist copyWith({String? id, String? nombre, int? orden, List<String>? ritmoIds}) =>
      BloqueSetlist(
          id: id ?? this.id,
          nombre: nombre ?? this.nombre,
          orden: orden ?? this.orden,
          ritmoIds: ritmoIds ?? this.ritmoIds,
          color: color);
  @override
  List<Object?> get props => [id, nombre, orden, ritmoIds, color];
}

List<BloqueSetlist> leerBloques(Map<String, dynamic> m) => [
      for (final b in m['bloques'] as List? ?? [])
        BloqueSetlist.fromMap(Map<String, dynamic>.from(b))
    ]..sort((a, b) => a.orden.compareTo(b.orden));

class PlantillaSetlist extends Equatable {
  const PlantillaSetlist({required this.id, required this.nombre, required this.bloques});
  final String id, nombre;
  final List<BloqueSetlist> bloques;
  static final converter = ModelConverter<PlantillaSetlist>(
      fromMap: (id, m) =>
          PlantillaSetlist(id: id, nombre: m['nombre'] as String, bloques: leerBloques(m)),
      toMap: (p) => {'nombre': p.nombre, 'bloques': p.bloques.map((b) => b.toMap()).toList()});
  @override
  List<Object?> get props => [id, nombre, bloques];
}
