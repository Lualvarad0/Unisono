import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Escala de letra de la Vista en vivo (Paso 5) — separada de la escala de
/// preparación que fija `AppTheme` (ver su doc). Cuatro pasos a propósito,
/// no un slider: en el escenario nadie quiere andar ajustando con
/// precisión, solo elegir "más grande" o "más chico" de un vistazo.
enum TamanoLetra { pequeno, mediano, grande, muyGrande }

extension TamanoLetraEscala on TamanoLetra {
  String get etiqueta => switch (this) {
        TamanoLetra.pequeno => 'Pequeño',
        TamanoLetra.mediano => 'Mediano',
        TamanoLetra.grande => 'Grande',
        TamanoLetra.muyGrande => 'Muy grande',
      };

  /// Tamaño base de la letra en Vista en vivo, en px — `_SeccionEnVivo`
  /// todavía lo achica un poco si la sección tiene muchas líneas, para no
  /// desbordar la pantalla.
  double get tamanoBaseLetra => switch (this) {
        TamanoLetra.pequeno => 22,
        TamanoLetra.mediano => 28,
        TamanoLetra.grande => 34,
        TamanoLetra.muyGrande => 40,
      };
}

/// Preferencias de apariencia (tema, tamaño de letra, mostrar acordes,
/// mantener pantalla encendida) — ver `AparienciaScreen`. Viven en
/// `SharedPreferences`, local al celular: son de lectura personal, no
/// datos del equipo, así que no van a Firestore.
///
/// Se crea una sola vez en `_AppAlabanzasState` (junto con
/// `Firebase.initializeApp`) y se registra como `ChangeNotifierProvider`
/// — cualquier pantalla la lee con `context.watch<PreferenciasService>()`
/// para reconstruirse cuando cambia, o `context.read<...>()` para solo
/// disparar un cambio sin escuchar.
class PreferenciasService extends ChangeNotifier {
  PreferenciasService(this._prefs);
  int get ordenRepertorio => _prefs.getInt('orden_repertorio') ?? 0;
  Future<void> cambiarOrdenRepertorio(int valor) async {
    await _prefs.setInt('orden_repertorio', valor);
    notifyListeners();
  }

  final SharedPreferences _prefs;

  static const _claveTema = 'apariencia_tema';
  static const _claveTamanoLetra = 'apariencia_tamano_letra';
  static const _claveMostrarAcordes = 'apariencia_mostrar_acordes';
  static const _clavePantallaEncendida = 'apariencia_pantalla_encendida';
  static const _claveEscalaTextoCancion = 'detalle_escala_texto_cancion';

  static Future<PreferenciasService> cargar() async {
    return PreferenciasService(await SharedPreferences.getInstance());
  }

  ThemeMode get temaModo {
    final guardado = _prefs.getString(_claveTema);
    return ThemeMode.values.firstWhere(
      (m) => m.name == guardado,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> cambiarTema(ThemeMode modo) async {
    await _prefs.setString(_claveTema, modo.name);
    notifyListeners();
  }

  TamanoLetra get tamanoLetra {
    final guardado = _prefs.getString(_claveTamanoLetra);
    return TamanoLetra.values.firstWhere(
      (t) => t.name == guardado,
      orElse: () => TamanoLetra.mediano,
    );
  }

  Future<void> cambiarTamanoLetra(TamanoLetra tamano) async {
    await _prefs.setString(_claveTamanoLetra, tamano.name);
    notifyListeners();
  }

  /// Preferencia personal de ver acordes en Vista en vivo — combina con
  /// (no reemplaza) el permiso por rol: quien es Cantante nunca ve
  /// acordes, lo tenga prendido o no; esto es para que un Músico o Líder
  /// pueda apagarlos y leer solo la letra si así lo prefiere.
  bool get mostrarAcordes => _prefs.getBool(_claveMostrarAcordes) ?? true;

  Future<void> cambiarMostrarAcordes(bool valor) async {
    await _prefs.setBool(_claveMostrarAcordes, valor);
    notifyListeners();
  }

  bool get mantenerPantallaEncendida => _prefs.getBool(_clavePantallaEncendida) ?? true;

  Future<void> cambiarMantenerPantallaEncendida(bool valor) async {
    await _prefs.setBool(_clavePantallaEncendida, valor);
    notifyListeners();
  }

  /// Escala de letra y acorde del control "A− A+" de la Vista de canción
  /// (Paso 5, no confundir con [tamanoLetra] de la Vista en vivo): entre
  /// 0.85× y 1.6×, en pasos de 0.1. 1.0 = tamaño base.
  double get escalaTextoCancion => _prefs.getDouble(_claveEscalaTextoCancion) ?? 1.0;

  Future<void> cambiarEscalaTextoCancion(double valor) async {
    await _prefs.setDouble(_claveEscalaTextoCancion, valor);
    notifyListeners();
  }

  String? plantillaSetlist(String equipoId) => _prefs.getString('plantilla_setlist_$equipoId');
  Future<void> recordarPlantilla(String equipoId, String plantillaId) async {
    await _prefs.setString('plantilla_setlist_$equipoId', plantillaId);
  }

  bool yaEntro(String usuario, String sesion) =>
      sesion.isNotEmpty && _prefs.getString('sesion_vivo_$usuario') == sesion;
  Future<void> recordarSesion(String usuario, String sesion) async {
    await _prefs.setString('sesion_vivo_$usuario', sesion);
  }

  bool notasPlegadas(String usuario) => _prefs.getBool('notas_vivo_$usuario') ?? false;
  Future<void> plegarNotas(String usuario, bool valor) async {
    await _prefs.setBool('notas_vivo_$usuario', valor);
  }

  static const _claveCodigoInvitacionPendiente = 'acceso_codigo_invitacion_pendiente';
  static const _claveIntencionCrearEquipo = 'acceso_intencion_crear_equipo';

  /// Código de "Tengo una invitación" (`CodigoInvitacionScreen`) guardado
  /// mientras quien lo recibió todavía no tiene cuenta — se usa para que
  /// `ElegirEquipoScreen` abra sola en modo unirse, con el código puesto y
  /// ya verificado, apenas esa cuenta entra por primera vez.
  String? get codigoInvitacionPendiente => _prefs.getString(_claveCodigoInvitacionPendiente);

  Future<void> guardarCodigoInvitacionPendiente(String codigo) async {
    await _prefs.setString(_claveCodigoInvitacionPendiente, codigo);
  }

  Future<void> borrarCodigoInvitacionPendiente() async {
    await _prefs.remove(_claveCodigoInvitacionPendiente);
  }

  /// Se marca al tocar "Crear equipo" en Bienvenida, antes de pasar por
  /// Crear cuenta — así `ElegirEquipoScreen` sabe abrir directo en modo
  /// crear una vez que esa cuenta queda lista, en vez de mostrar la
  /// elección otra vez.
  bool get intencionCrearEquipoPendiente => _prefs.getBool(_claveIntencionCrearEquipo) ?? false;

  Future<void> marcarIntencionCrearEquipo() async {
    await _prefs.setBool(_claveIntencionCrearEquipo, true);
  }

  Future<void> borrarIntencionCrearEquipo() async {
    await _prefs.remove(_claveIntencionCrearEquipo);
  }
}
