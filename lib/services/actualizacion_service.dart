import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Aviso de "hay una versión nueva" dentro de la app — ver
/// `firestore.rules` (`config/version`, lectura pública) y la Cloud
/// Function `onNuevaVersionPublicada`. El documento lo escribe la
/// función `revisarNuevaVersion` al detectar un release nuevo en GitHub:
/// no hay ninguna pantalla ni botón en la app que lo escriba.
///
/// Esto es el refuerzo "siempre visible" del aviso — el push que manda
/// la Cloud Function depende de que el token FCM esté guardado y de que
/// el sistema no lo haya recortado; este chequeo en cambio corre cada
/// vez que se abre `PrincipalShellScreen`, así que a alguien que se
/// perdió el push (notificaciones apagadas, celular sin internet ese
/// día) igual se le muestra la próxima vez que abra la app.
class ActualizacionService {
  ActualizacionService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _firestore.collection('config').doc('version');

  /// `null` si todavía no existe el documento (proyecto recién creado,
  /// nunca se publicó un release con este mecanismo) o si a la versión
  /// instalada no le corresponde ningún aviso.
  Stream<VersionDisponible?> watchVersionDisponible() async* {
    final instalada = await _versionInstalada();
    yield* _doc.snapshots().map((snapshot) {
      final datos = snapshot.data();
      final version = datos?['version'] as String?;
      if (version == null || !_esMasNueva(version, instalada)) return null;
      return VersionDisponible(
        version: version,
        notas: datos?['notas'] as String?,
      );
    });
  }

  Future<String> _versionInstalada() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  /// Compara versiones "x.y.z" por partes numéricas — alcanza para el
  /// `version:` de `pubspec.yaml`, no hace falta un paquete de semver
  /// completo (sin soporte para sufijos `-beta`, etc., que esta app no usa).
  static bool _esMasNueva(String remota, String instalada) {
    final partesRemota = remota.split('.').map(int.tryParse).toList();
    final partesInstalada = instalada.split('.').map(int.tryParse).toList();
    for (var i = 0; i < partesRemota.length || i < partesInstalada.length; i++) {
      final r = i < partesRemota.length ? (partesRemota[i] ?? 0) : 0;
      final l = i < partesInstalada.length ? (partesInstalada[i] ?? 0) : 0;
      if (r != l) return r > l;
    }
    return false;
  }
}

class VersionDisponible {
  const VersionDisponible({required this.version, this.notas});

  final String version;
  final String? notas;
}
