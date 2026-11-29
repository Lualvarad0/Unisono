import 'package:cloud_functions/cloud_functions.dart';

import 'package:app_alabanzas/core/firestore/equipo_collections.dart';
import 'package:app_alabanzas/core/firestore/firestore_repository.dart';
import 'package:app_alabanzas/core/firestore/get_con_respaldo.dart';
import 'package:app_alabanzas/models/miembro.dart';

/// Acceso a la subcolección `equipos/{equipoId}/miembros`.
class MiembroRepository extends FirestoreRepository<Miembro> {
  MiembroRepository({required this.equipoId})
      : super(
          coleccionDeEquipo(equipoId, 'miembros').withConverter<Miembro>(
            fromFirestore: Miembro.converter.fromFirestore,
            toFirestore: Miembro.converter.toFirestore,
          ),
        );

  final String equipoId;

  /// El perfil de integrante ya vinculado a esta cuenta de Firebase Auth,
  /// si existe, DENTRO de este equipo. Para saber en qué equipo buscar en
  /// primer lugar, ver `UsuarioEquipoRepository`.
  Future<Miembro?> buscarPorUid(String uid) async {
    final resultado = await consultarConRespaldo(
      collection.where('uid', isEqualTo: uid).limit(1),
    );
    if (resultado.docs.isEmpty) return null;
    return resultado.docs.first.data();
  }

  /// Perfiles invitados todavía sin reclamar — es lo que ve quien se
  /// está uniendo con un código para elegir su nombre de la lista, ANTES
  /// de pertenecer al equipo (ver `ElegirEquipoScreen`).
  ///
  /// A propósito una query con `.where('uid', isNull: true)` y no
  /// `fetchAll()` filtrado del lado del cliente: `firestore.rules` deja
  /// leer un `Miembro` sin reclamar a cualquier autenticado (todavía no
  /// hay forma de pertenecer al equipo en este punto), pero NO deja leer
  /// los que ya tienen dueño — y Firestore solo puede validar esa regla
  /// si la propia query ya viene filtrada así: una query sin filtro que
  /// pudiera devolver un documento ajeno se rechaza entera, no se
  /// recorta sola.
  Future<List<Miembro>> fetchSinReclamar() async {
    final resultado =
        await consultarConRespaldo(collection.where('uid', isNull: true));
    return resultado.docs.map((doc) => doc.data()).toList();
  }

  /// Próximo número libre para `instrumento` dentro de este equipo —
  /// "por orden de llegada" (quien ya estaba se queda con el suyo, el
  /// que recién lo elige se suma al final) — excluye `excluirMiembroId`
  /// (quien está guardando su propio perfil ahora mismo) para no
  /// contarse a sí mismo si ya tenía ese mismo instrumento antes.
  Future<int> siguienteOrdenInstrumento(
    String instrumento, {
    String? excluirMiembroId,
  }) async {
    final equipo = await fetchAll();
    final existentes = equipo
        .where((m) => m.id != excluirMiembroId && m.instrumento == instrumento)
        .map((m) => m.ordenInstrumento)
        .whereType<int>();
    if (existentes.isEmpty) return 1;
    return existentes.reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Alternativa a compartir el código a mano (ver `InvitarMiembroScreen`,
  /// botón "Copiar mensaje"): manda el mismo código por correo con la
  /// plantilla de Unísono. Pasa por la Cloud Function callable
  /// `enviarInvitacionCorreo` — necesita el Admin SDK para mandar con
  /// Resend sin exponer la API key al cliente, y ahí también se valida
  /// que quien invita sea líder de este equipo.
  Future<void> invitarPorCorreo({
    required String email,
    required String nombreInvitado,
    required String rolTexto,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('enviarInvitacionCorreo').call({
      'equipoId': equipoId,
      'email': email.trim(),
      'nombreInvitado': nombreInvitado,
      'rolTexto': rolTexto,
    });
  }
}
