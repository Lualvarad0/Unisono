import 'estado_en_vivo_local.dart';
import 'bloque_setlist.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'package:app_alabanzas/core/firestore/model_converter.dart';
import 'package:app_alabanzas/models/setlist_entry.dart';

/// Un servicio/ensayo con su setlist ordenado. Es el documento que la
/// Vista Líder transmite por la Capa 2 (`actividadId` + índice de canción
/// activa) para que los demás celulares sepan qué mostrar.
class Actividad extends Equatable {
  const Actividad({
    required this.id,
    required this.nombre,
    required this.fecha,
    this.setlist = const [],
    this.bloques = const [],
    this.cancionActivaId,
    this.pasoActivoIndice,
    this.vueltaExtra = 0,
    this.estadoEnVivo,
    this.seccionActivaIndice = 0,
  });

  final String id;
  final String nombre;
  final DateTime fecha;
  final List<SetlistEntry> setlist;
  final List<BloqueSetlist> bloques;

  /// Posición del recorrido completo. Null si se detuvo o el líder usa v1.
  final int? pasoActivoIndice;
  final int vueltaExtra;
  final EstadoEnVivoLocal? estadoEnVivo;
  bool get enVivo => pasoActivoIndice != null || cancionActivaId != null;

  /// Identificador estable al volver a leer un documento anterior a los bloques.
  static const legado = BloqueSetlist(id: 'setlist', nombre: 'Setlist', orden: 0);
  List<BloqueSetlist> get bloquesOrdenados {
    if (bloques.isEmpty) return [legado];
    final lista = [...bloques]..sort((a, b) => a.orden.compareTo(b.orden));
    if (setlist.any((e) => !lista.any((b) => b.id == e.bloqueId)) &&
        !lista.any((b) => b.id == legado.id)) {
      lista.add(legado.copyWith(orden: lista.length, nombre: 'Sin bloque'));
    }
    return lista;
  }

  List<SetlistEntry> get entradasOrdenadas {
    final lista = bloquesOrdenados;
    final ids = lista.map((b) => b.id).toSet();
    final grupos = <String, List<SetlistEntry>>{};
    for (final e in setlist) {
      final id = ids.contains(e.bloqueId) ? e.bloqueId! : legado.id;
      (grupos[id] ??= []).add(e.bloqueId == id ? e : e.copyWith(bloqueId: id));
    }
    for (final grupo in grupos.values) {
      grupo.sort((a, b) => a.orden.compareTo(b.orden));
    }
    return [for (final b in lista) ...?grupos[b.id]];
  }

  /// Campos de compatibilidad para lectores anteriores al recorrido v2.
  /// Firestore y Nearby publican la misma canción y sección de origen.
  final String? cancionActivaId;

  /// Qué sección de esa canción (índice sobre `CancionChordPro.secciones`)
  /// está mostrando el líder — `VistaEnVivoScreen` avanza esto de a una a
  /// medida que el líder pasa de sección.
  final int seccionActivaIndice;

  factory Actividad.fromMap(String id, Map<String, dynamic> map) {
    final setlistRaw = map['setlist'] as List<dynamic>? ?? const [];
    final entradas = setlistRaw
        .map((e) => SetlistEntry.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.orden.compareTo(b.orden));
    final actividad = Actividad(
      bloques: leerBloques(map),
      id: id,
      nombre: map['nombre'] as String? ?? '',
      fecha: (map['fecha'] as Timestamp?)?.toDate() ?? DateTime.now(),
      setlist: entradas,
      pasoActivoIndice: (map['pasoActivoIndice'] as num?)?.toInt(),
      vueltaExtra: (map['vueltaExtra'] as num?)?.toInt() ?? 0,
      estadoEnVivo: map['estadoEnVivo'] is Map
          ? EstadoEnVivoLocal.fromJson(
              {...Map<String, dynamic>.from(map['estadoEnVivo'] as Map), 'actividadId': id})
          : null,
      cancionActivaId: map['cancionActivaId'] as String?,
      seccionActivaIndice: (map['seccionActivaIndice'] as num?)?.toInt() ?? 0,
    );
    return actividad.copyWith(
        bloques: actividad.bloquesOrdenados, setlist: actividad.entradasOrdenadas);
  }

  Map<String, dynamic> toMap() => {
        'nombre': nombre,
        'fecha': Timestamp.fromDate(fecha),
        'bloques': bloquesOrdenados.map((b) => b.toMap()).toList(),
        'setlist': entradasOrdenadas.map((e) => e.toMap()).toList(),
        'pasoActivoIndice': pasoActivoIndice,
        'vueltaExtra': vueltaExtra,
        'estadoEnVivo': estadoEnVivo?.toJson(),
        'cancionActivaId': cancionActivaId,
        'seccionActivaIndice': seccionActivaIndice,
      };

  Actividad copyWith({
    String? nombre,
    DateTime? fecha,
    List<SetlistEntry>? setlist,
    List<BloqueSetlist>? bloques,
    String? cancionActivaId,
    int? pasoActivoIndice,
    int? vueltaExtra,
    EstadoEnVivoLocal? estadoEnVivo,
    bool limpiarCancionActiva = false,
    int? seccionActivaIndice,
  }) {
    return Actividad(
      id: id,
      nombre: nombre ?? this.nombre,
      fecha: fecha ?? this.fecha,
      setlist: setlist ?? this.setlist,
      bloques: bloques ?? this.bloques,
      pasoActivoIndice: limpiarCancionActiva ? null : pasoActivoIndice ?? this.pasoActivoIndice,
      vueltaExtra: limpiarCancionActiva ? 0 : vueltaExtra ?? this.vueltaExtra,
      estadoEnVivo: limpiarCancionActiva ? null : estadoEnVivo ?? this.estadoEnVivo,
      cancionActivaId: limpiarCancionActiva ? null : (cancionActivaId ?? this.cancionActivaId),
      seccionActivaIndice: seccionActivaIndice ?? this.seccionActivaIndice,
    );
  }

  static final converter = ModelConverter<Actividad>(
    fromMap: Actividad.fromMap,
    toMap: (a) => a.toMap(),
  );

  @override
  List<Object?> get props => [
        id,
        nombre,
        fecha,
        bloques,
        setlist,
        cancionActivaId,
        seccionActivaIndice,
        pasoActivoIndice,
        vueltaExtra,
        estadoEnVivo
      ];
}
