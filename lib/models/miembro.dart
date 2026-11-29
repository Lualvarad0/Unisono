import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'package:app_alabanzas/core/firestore/model_converter.dart';

/// Roles que puede tener un integrante del grupo. Una persona puede tener
/// varios a la vez (ej. alguien que toca guitarra y también canta).
enum RolMiembro { lider, musico, cantante }

/// Nombre para mostrar de cada rol — un solo lugar para esto en vez de
/// repetir el mapeo en cada pantalla que lista o edita roles (Mi equipo,
/// Mi perfil).
extension RolMiembroNombre on RolMiembro {
  String get nombreVisible => switch (this) {
        RolMiembro.lider => 'Líder',
        RolMiembro.musico => 'Músico',
        RolMiembro.cantante => 'Cantante',
      };
}

/// Opciones fijas que ofrece el selector de instrumento en Editar mi
/// perfil — "Otro" es la válvula de escape para lo que no está en la
/// lista; cuando alguien la elige, el texto que escribe pasa a ser el
/// `instrumento` guardado (no la palabra "Otro" misma).
const instrumentosPredefinidos = [
  'Batería',
  'Guitarra',
  'Bajo',
  'Piano',
  'Voz',
  'Corista',
  'Otro',
];

/// Qué tan cómodo está alguien con su instrumento — informativo nada más
/// (no cambia permisos ni funcionalidad), pensado para que el líder sepa
/// a quién pedirle qué a la hora de armar un setlist.
enum NivelInstrumento { principiante, intermedio, avanzado }

extension NivelInstrumentoNombre on NivelInstrumento {
  String get nombreVisible => switch (this) {
        NivelInstrumento.principiante => 'Principiante',
        NivelInstrumento.intermedio => 'Intermedio',
        NivelInstrumento.avanzado => 'Avanzado',
      };
}

/// Un integrante del grupo de alabanza.
class Miembro extends Equatable {
  const Miembro({
    required this.id,
    required this.nombre,
    this.apellido = '',
    required this.roles,
    this.uid,
    this.fechaNacimiento,
    this.telefono,
    this.instrumento,
    this.ordenInstrumento,
    this.nivelInstrumento,
    this.fotoUrl,
    this.fcmToken,
  });

  final String id;
  final String nombre;
  final String apellido;
  final List<RolMiembro> roles;

  /// UID de Firebase Auth de la cuenta vinculada a este integrante. `null`
  /// hasta que alguien "reclama" este perfil en la pantalla de Selección
  /// de rol (Paso Acceso) — antes de eso el perfil existe en Firestore
  /// pero todavía no hay ninguna cuenta logueada detrás. También es el
  /// estado de un integrante recién invitado por el líder (ver
  /// `InvitarMiembroScreen`): existe en el equipo pero todavía nadie está
  /// logueado como esa persona.
  final String? uid;

  final DateTime? fechaNacimiento;

  /// Para coordinar por fuera de la app (avisar un cambio de última hora,
  /// etc.) — texto libre para no forzar un formato de número.
  final String? telefono;

  /// Ej. "Guitarra", "Batería", "Voz". Viene del selector de
  /// `instrumentosPredefinidos` en Editar mi perfil; si alguien elige
  /// "Otro" ahí, este campo guarda lo que escribió, no la palabra "Otro".
  final String? instrumento;

  /// Puesto entre quienes comparten el mismo `instrumento` en el equipo
  /// — "Guitarra 1", "Guitarra 2" — asignado por orden de llegada (ver
  /// `MiembroRepository.siguienteOrdenInstrumento`) pero reasignable a
  /// mano por el líder (ver `_DialogoEditarMiembro` en
  /// `equipo_screen.dart`). Solo importa — y solo se muestra, ver
  /// `Miembro.etiquetaInstrumento` — cuando hay más de una persona con
  /// el mismo instrumento; con una sola, alcanza con el nombre solo.
  final int? ordenInstrumento;

  final NivelInstrumento? nivelInstrumento;

  /// URL de descarga en Firebase Storage — ver `FotoPerfilService`. `null`
  /// mientras no se eligió ninguna: el avatar cae a las iniciales del
  /// nombre (ver `_Avatar` en `perfil_screen.dart`), nunca a un ícono
  /// genérico vacío.
  final String? fotoUrl;

  /// Token de FCM del último dispositivo donde esta persona inició
  /// sesión — ver `NotificacionesService`. Un solo token por Miembro a
  /// propósito (no una lista): el push va al último celular donde
  /// abrió sesión, no a todos los que usó alguna vez. Cambia cada vez
  /// que Firebase rota el token o cuando alguien inicia sesión de
  /// nuevo en otro dispositivo.
  final String? fcmToken;

  String get nombreCompleto =>
      apellido.isEmpty ? nombre : '$nombre $apellido';

  /// Edad calculada a partir de `fechaNacimiento` en vez de guardarse
  /// aparte — así nunca queda desincronizada (la edad cambia sola con el
  /// tiempo, la fecha de nacimiento no).
  int? get edad {
    final fecha = fechaNacimiento;
    if (fecha == null) return null;
    final ahora = DateTime.now();
    var edad = ahora.year - fecha.year;
    final todaviaNoCumple = ahora.month < fecha.month ||
        (ahora.month == fecha.month && ahora.day < fecha.day);
    if (todaviaNoCumple) edad--;
    return edad;
  }

  /// Fracción (0.0–1.0) de los campos opcionales del perfil que ya están
  /// completos — para la barra de progreso en Mi perfil. `nombre` y
  /// `roles` quedan afuera de la cuenta: ya son obligatorios desde
  /// Selección de rol, no algo que falte "completar".
  double get progresoPerfil {
    final campos = [
      apellido.isNotEmpty,
      fechaNacimiento != null,
      telefono != null && telefono!.isNotEmpty,
      instrumento != null && instrumento!.isNotEmpty,
      nivelInstrumento != null,
    ];
    return campos.where((completo) => completo).length / campos.length;
  }

  /// Texto a mostrar para el instrumento de esta persona DENTRO de
  /// `equipo` (la lista completa de integrantes del equipo, con roles o
  /// sin ellos) — `null` si no tiene instrumento definido. Agrega el
  /// número ("Guitarra 2") solo cuando hay más de una persona con el
  /// mismo `instrumento` en el equipo; si es la única, queda sin número.
  String? etiquetaInstrumento(List<Miembro> equipo) {
    final propio = instrumento;
    if (propio == null || propio.isEmpty) return null;
    final companeros = equipo.where((m) => m.instrumento == propio);
    if (companeros.length <= 1) return propio;
    final orden = ordenInstrumento;
    return orden == null ? propio : '$propio $orden';
  }

  factory Miembro.fromMap(String id, Map<String, dynamic> map) {
    final rolesRaw = map['roles'] as List<dynamic>? ?? const [];
    final nivelRaw = map['nivelInstrumento'] as String?;
    return Miembro(
      id: id,
      nombre: map['nombre'] as String? ?? '',
      apellido: map['apellido'] as String? ?? '',
      roles: rolesRaw
          .map(
            (r) => RolMiembro.values.firstWhere(
              (rol) => rol.name == r,
              orElse: () => RolMiembro.musico,
            ),
          )
          .toList(),
      uid: map['uid'] as String?,
      fechaNacimiento: (map['fechaNacimiento'] as Timestamp?)?.toDate(),
      telefono: map['telefono'] as String?,
      instrumento: map['instrumento'] as String?,
      ordenInstrumento: map['ordenInstrumento'] as int?,
      nivelInstrumento: nivelRaw == null
          ? null
          : NivelInstrumento.values.firstWhere(
              (n) => n.name == nivelRaw,
              orElse: () => NivelInstrumento.principiante,
            ),
      fotoUrl: map['fotoUrl'] as String?,
      fcmToken: map['fcmToken'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'nombre': nombre,
        'apellido': apellido,
        'roles': roles.map((r) => r.name).toList(),
        'uid': uid,
        'fechaNacimiento': fechaNacimiento == null
            ? null
            : Timestamp.fromDate(fechaNacimiento!),
        'telefono': telefono,
        'instrumento': instrumento,
        'ordenInstrumento': ordenInstrumento,
        'nivelInstrumento': nivelInstrumento?.name,
        'fotoUrl': fotoUrl,
        'fcmToken': fcmToken,
      };

  Miembro copyWith({
    String? nombre,
    List<RolMiembro>? roles,
    String? uid,
    bool limpiarUid = false,
    String? fotoUrl,
    bool limpiarFoto = false,
    String? fcmToken,
    int? ordenInstrumento,
  }) {
    return Miembro(
      id: id,
      nombre: nombre ?? this.nombre,
      apellido: apellido,
      roles: roles ?? this.roles,
      uid: limpiarUid ? null : (uid ?? this.uid),
      fechaNacimiento: fechaNacimiento,
      telefono: telefono,
      instrumento: instrumento,
      ordenInstrumento: ordenInstrumento ?? this.ordenInstrumento,
      nivelInstrumento: nivelInstrumento,
      fotoUrl: limpiarFoto ? null : (fotoUrl ?? this.fotoUrl),
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  static final converter = ModelConverter<Miembro>(
    fromMap: Miembro.fromMap,
    toMap: (m) => m.toMap(),
  );

  @override
  List<Object?> get props => [
        id,
        nombre,
        apellido,
        roles,
        uid,
        fechaNacimiento,
        telefono,
        instrumento,
        ordenInstrumento,
        nivelInstrumento,
        fotoUrl,
        fcmToken,
      ];
}
