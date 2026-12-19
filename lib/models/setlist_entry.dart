import 'package:equatable/equatable.dart';

/// Una entrada del setlist de una Actividad. No es un documento propio de
/// Firestore: vive embebida en el arreglo `setlist` del documento
/// `Actividad`, porque siempre se lee y se escribe como una unidad (armar
/// o reordenar un setlist completo), así que no gana nada estar en su
/// propia subcolección — y una subcolección no se lee de un tirón offline.
class SetlistEntry extends Equatable {
  const SetlistEntry({
    required this.cancionId,
    required this.orden,
    required this.cantanteId,
    this.tonoAsignado = 0,
    this.bloqueId,
    this.enganchadaConSiguiente = false,
  });

  final String cancionId;

  /// Posición relativa al bloque, desde cero.
  final int orden;
  final String? bloqueId;
  final bool enganchadaConSiguiente;

  /// Referencia a `Miembro.id`.
  final String cantanteId;

  /// Offset en semitonos respecto al tono original de la canción, para
  /// ese día puntual.
  final int tonoAsignado;

  factory SetlistEntry.fromMap(Map<String, dynamic> map) {
    return SetlistEntry(
      cancionId: map['cancionId'] as String? ?? '',
      bloqueId: map['bloqueId'] as String?,
      enganchadaConSiguiente: map['enganchadaConSiguiente'] as bool? ?? false,
      orden: (map['orden'] as num?)?.toInt() ?? 0,
      cantanteId: map['cantanteId'] as String? ?? '',
      tonoAsignado: (map['tonoAsignado'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'cancionId': cancionId,
        'orden': orden,
        'bloqueId': bloqueId,
        'enganchadaConSiguiente': enganchadaConSiguiente,
        'cantanteId': cantanteId,
        'tonoAsignado': tonoAsignado,
      };

  SetlistEntry copyWith({
    String? cancionId,
    int? orden,
    String? bloqueId,
    bool? enganchadaConSiguiente,
    String? cantanteId,
    int? tonoAsignado,
  }) {
    return SetlistEntry(
      cancionId: cancionId ?? this.cancionId,
      orden: orden ?? this.orden,
      bloqueId: bloqueId ?? this.bloqueId,
      enganchadaConSiguiente: enganchadaConSiguiente ?? this.enganchadaConSiguiente,
      cantanteId: cantanteId ?? this.cantanteId,
      tonoAsignado: tonoAsignado ?? this.tonoAsignado,
    );
  }

  @override
  List<Object?> get props =>
      [cancionId, orden, cantanteId, tonoAsignado, bloqueId, enganchadaConSiguiente];
}
