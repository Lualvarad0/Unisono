import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

/// Tipo MIME de una imagen según sus primeros bytes. No se usa la
/// extensión porque `image_picker` puede recomprimir a JPEG conservando el
/// nombre original. Devuelve `null` si no es un formato conocido.
String? tipoDeImagen(List<int> bytes) {
  final cabecera = String.fromCharCodes(bytes.take(12));
  if (cabecera.startsWith('\xFF\xD8\xFF')) return 'image/jpeg';
  if (cabecera.startsWith('\x89PNG\r\n\x1A\n')) return 'image/png';
  if (cabecera.startsWith('GIF8')) return 'image/gif';
  if (cabecera.startsWith('RIFF') && cabecera.endsWith('WEBP')) {
    return 'image/webp';
  }
  return null;
}

/// Elige y sube la foto de perfil a Firebase Storage — Firestore no es
/// para archivos binarios, así que el documento del `Miembro` solo guarda
/// la URL de descarga (`fotoUrl`), no la imagen en sí.
///
/// Un archivo por persona a propósito (`perfiles/<uid>/foto.jpg`, siempre
/// el mismo nombre): cada foto nueva pisa la anterior en vez de acumular
/// archivos huérfanos en Storage que nadie referencia ni borra. El `uid`
/// va en su propio segmento de carpeta (no `<uid>.jpg` pegado) porque las
/// reglas de seguridad de Storage no permiten mezclar un wildcard con un
/// sufijo literal dentro del mismo segmento — ver `storage.rules`.
class FotoPerfilService {
  FotoPerfilService({ImagePicker? picker, FirebaseStorage? storage})
      : _picker = picker ?? ImagePicker(),
        _storage = storage ?? FirebaseStorage.instance;

  final ImagePicker _picker;
  final FirebaseStorage _storage;

  /// Abre la galería, comprime a un tamaño razonable para un avatar
  /// (evita subir fotos de varios MB sin necesidad) y sube el resultado.
  /// Devuelve la URL de descarga, o `null` si se canceló la selección.
  Future<String?> elegirYSubir(String uid) async {
    final elegida = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (elegida == null) return null;

    final referencia = _storage.ref('perfiles/$uid/foto.jpg');
    final archivo = File(elegida.path);
    final cabecera = await archivo.openRead(0, 12).expand((b) => b).toList();
    // Sin tipo explícito, Android sube el archivo como
    // `application/octet-stream` — ver `perfiles` en `storage.rules`.
    await referencia.putFile(
      archivo,
      SettableMetadata(contentType: tipoDeImagen(cabecera) ?? 'image/jpeg'),
    );
    return referencia.getDownloadURL();
  }
}
