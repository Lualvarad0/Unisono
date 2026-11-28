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
  AutenticacionService({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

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
      throw AutenticacionExcepcion(_mensaje(e.code));
    }
  }

  Future<void> crearCuenta({
    required String email,
    required String contrasena,
  }) async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email,
        password: contrasena,
      );
    } on FirebaseAuthException catch (e) {
      throw AutenticacionExcepcion(_mensaje(e.code));
    }
  }

  /// A propósito NO avisa si el correo no tiene cuenta (`user-not-found`):
  /// quien pide "Olvidé mi contraseña" ve el mismo resultado exista o no
  /// esa cuenta. Si no, cualquiera podría usar este formulario para
  /// probar una lista de correos y descubrir cuáles están registrados en
  /// la app — ni falta usar la contraseña real de nadie para esa fuga.
  Future<void> recuperarContrasena({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') return;
      throw AutenticacionExcepcion(_mensaje(e.code));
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
      await _auth.signInWithCredential(credencial);
      return true;
    } on FirebaseAuthException catch (e) {
      throw AutenticacionExcepcion(_mensaje(e.code));
    } catch (_) {
      throw const AutenticacionExcepcion(
        'No se pudo iniciar sesión con Google. Probá de nuevo.',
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
  const AutenticacionExcepcion(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}
