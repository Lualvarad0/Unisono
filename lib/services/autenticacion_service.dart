import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Envoltorio sobre `FirebaseAuth` para las pantallas de Acceso (Splash,
/// Login, Crear cuenta, Recuperar contraseña). Traduce los códigos de
/// error de Firebase a mensajes en español que alguien sin conocimiento
/// técnico puede entender — nadie del equipo debería ver
/// `invalid-credential` en una alerta.
///
/// A diferencia del contenido (Capa 1, que funciona sin internet gracias
/// a la caché de Firestore), iniciar/crear sesión SÍ necesita conexión la
/// primera vez — Firebase Auth no tiene modo offline para eso.
class AutenticacionService {
  AutenticacionService({FirebaseAuth? firebaseAuth, FirebaseFunctions? functions})
      : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  /// `null` cuando no hay nadie logueado. Lo escucha la pantalla Splash
  /// para decidir a dónde mandar a cada uno al abrir la app.
  Stream<User?> get estadoDeSesion => _auth.authStateChanges();

  User? get usuarioActual => _auth.currentUser;

  Future<void> iniciarSesion({
    required String email,
    required String contrasena,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email,
        password: contrasena,
      );
    } on FirebaseAuthException catch (e) {
      throw AutenticacionExcepcion(_mensaje(e.code), sinConexion: e.code == _codigoSinConexion);
    }
  }

  Future<void> crearCuenta({
    required String email,
    required String contrasena,
  }) async {
    try {
      final credencial = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: contrasena,
      );
      await _marcarBienvenidaPendiente(credencial.user);
    } on FirebaseAuthException catch (e) {
      throw AutenticacionExcepcion(_mensaje(e.code), sinConexion: e.code == _codigoSinConexion);
    }
  }

  /// Marca `bienvenidasPendientes/{uid}` para que la Cloud Function
  /// `alCrearCuenta` (ver `functions/index.js`) mande el correo de
  /// bienvenida — desacoplado a propósito: si esto falla (sin conexión
  /// en el peor momento, por ejemplo) no debe frenar ni hacer fallar el
  /// alta real, que ya ocurrió en Firebase Auth. El correo es "nice to
  /// have", la cuenta no.
  Future<void> _marcarBienvenidaPendiente(User? user) async {
    if (user?.email == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('bienvenidasPendientes')
          .doc(user!.uid)
          .set({
        'email': user.email,
        'creadoEn': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Ver comentario arriba: nunca debe propagarse.
    }
  }

  /// Pasa por la Cloud Function `enviarCorreoRecuperacion` en vez de
  /// `_auth.sendPasswordResetEmail` directo: así el correo sale con la
  /// plantilla HTML con la marca de Unísono (ver `functions/correos.js`)
  /// en vez de la plantilla de texto plano de Firebase Console.
  ///
  /// A propósito NO avisa si el correo no tiene cuenta: quien pide
  /// "Olvidé mi contraseña" ve el mismo resultado exista o no esa
  /// cuenta — la función del servidor ya hace esa parte (responde
  /// success igual), esto solo traduce fallas reales (sin conexión,
  /// demasiados intentos).
  Future<void> recuperarContrasena({required String email}) async {
    try {
      await _functions.httpsCallable('enviarCorreoRecuperacion').call({'email': email});
    } on FirebaseFunctionsException catch (e) {
      throw AutenticacionExcepcion(switch (e.code) {
        'invalid-argument' => e.message ?? 'Ese correo no parece válido.',
        'resource-exhausted' =>
          'Demasiados intentos — espera un momento y prueba de nuevo.',
        'unavailable' =>
          'Sin conexión — para pedir el correo de recuperación hace falta internet.',
        _ => 'Algo no funcionó. Prueba de nuevo en un momento.',
      });
    }
  }

  /// "Continuar con Google" en Login — a diferencia de
  /// email+contraseña, no hace falta un paso de "Crear cuenta" separado:
  /// `signInWithCredential` crea la cuenta sola la primera vez que ese
  /// Google aparece, y entra directo las veces siguientes.
  ///
  /// Requiere que el proveedor Google esté habilitado en Firebase
  /// Console y el SHA-1 del certificado de firma cargado ahí (ver
  /// README) — sin eso, Google Sign-In falla con un error nativo
  /// (`ApiException: 10`) que cae en el catch genérico de abajo.
  /// `false` significa que canceló el selector de cuenta de Google —
  /// no es un error, pero quien llama necesita distinguirlo de un
  /// inicio de sesión real para no navegar como si hubiera entrado.
  Future<bool> iniciarSesionConGoogle() async {
    try {
      final cuentaGoogle = await GoogleSignIn().signIn();
      if (cuentaGoogle == null) return false;
      final credencialesGoogle = await cuentaGoogle.authentication;
      final credencial = GoogleAuthProvider.credential(
        accessToken: credencialesGoogle.accessToken,
        idToken: credencialesGoogle.idToken,
      );
      final resultado = await _auth.signInWithCredential(credencial);
      if (resultado.additionalUserInfo?.isNewUser ?? false) {
        await _marcarBienvenidaPendiente(resultado.user);
      }
      return true;
    } on FirebaseAuthException catch (e) {
      throw AutenticacionExcepcion(_mensaje(e.code), sinConexion: e.code == _codigoSinConexion);
    } catch (_) {
      throw const AutenticacionExcepcion(
        'No se pudo iniciar sesión con Google. Prueba de nuevo.',
      );
    }
  }

  /// También cierra la sesión de Google si se entró con ese método —
  /// sin esto, el selector de cuentas de Google se salta derecho a la
  /// misma cuenta la próxima vez, sin dejar elegir otra.
  Future<void> cerrarSesion() async {
    await GoogleSignIn().signOut();
    await _auth.signOut();
  }

  static const _codigoSinConexion = 'network-request-failed';

  static String _mensaje(String codigo) => switch (codigo) {
        'invalid-email' => 'Ese correo no parece válido.',
        'user-disabled' => 'Esta cuenta fue deshabilitada.',
        'user-not-found' => 'No hay ninguna cuenta con ese correo.',
        'wrong-password' => 'La contraseña no es correcta.',
        'invalid-credential' => 'Correo o contraseña incorrectos.',
        'email-already-in-use' => 'Ya existe una cuenta con ese correo.',
        'weak-password' => 'La contraseña necesita al menos 6 caracteres.',
        'too-many-requests' =>
          'Demasiados intentos — espera un momento y prueba de nuevo.',
        'network-request-failed' =>
          'Sin conexión — para entrar o crear una cuenta hace falta '
              'internet, aunque después la app funcione sin ella.',
        _ => 'Algo no funcionó. Prueba de nuevo en un momento.',
      };
}

/// Error de autenticación ya traducido a un mensaje que se puede mostrar
/// directo en pantalla.
class AutenticacionExcepcion implements Exception {
  const AutenticacionExcepcion(this.mensaje, {this.sinConexion = false});

  final String mensaje;

  /// `true` cuando Firebase Auth falló específicamente por falta de
  /// conexión — a diferencia de un error de credenciales, la pantalla
  /// muestra esto como aviso informativo (ámbar), no como error de campo.
  final bool sinConexion;

  @override
  String toString() => mensaje;
}
