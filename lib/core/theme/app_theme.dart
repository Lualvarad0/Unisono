import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sistema visual "Nocturne", tomado del prototipo de diseño (32
/// pantallas): Inter en todo el texto, radios de 8px, y un acento blurple
/// que se usa como línea/resplandor — nunca como relleno grande de fondo.
/// Oscuro sigue siendo la base del diseño, pero ahora hay tema claro
/// también y el usuario elige Sistema/Claro/Oscuro desde Perfil →
/// Apariencia — ver `PreferenciasService` y `AparienciaScreen`.
///
/// Las superficies (fondo, tarjeta, campo) son gris neutro de verdad, no
/// derivadas de `ColorScheme.fromSeed` — ese constructor tiñe TODO de la
/// tonalidad del seed, campos y tarjetas incluidos, y el resultado
/// termina leyéndose como "toda la app es del color de acento" en vez de
/// "la app es gris con un acento de color". Acá el acento (`acento`, abajo)
/// queda reservado a lo que de verdad es acento: botones, selección
/// activa, foco — nunca el fondo general.
///
/// Las vistas de Músico y Cantante (Paso 5) parten de acá pero además
/// suben el tamaño de letra puntual del bloque de la canción activa — dos
/// escalas de tipo separadas: preparación (13–25px) y en vivo (letra
/// 26–40px, acorde 15–17px). Acá solo se fija la escala de preparación.
class AppTheme {
  static const peligro = Color(0xffc9344f);
  static const toastTexto = Color(0xfff4f4f5);
  static const toastAccion = Color(0xff9dbbff);
  AppTheme._();

  static const acento = Color(0xFF2F6FED);
  static const radio = 8.0;

  /// Ningún estado de sincronización usa rojo de error — sin Internet no
  /// es un fallo. Rojo queda reservado para errores de verdad (ej. login).
  static const error = Color(0xFFE0526B);

  /// Verde reservado para "todo en orden" (sincronizado, en línea,
  /// disponible offline) — el único lugar de la app donde el estado se
  /// comunica con un color que no es ni el acento ni un color de
  /// superficie.
  static const exito = Color(0xFF4CAF50);

  /// Color del texto del acorde en `LineaChordProWidget` y en las fichas de
  /// acorde de una sección de solo acordes (Vista de canción, Paso 5).
  /// Nunca `acento`/`primary`: en oscuro, `#2F6FED` no llega a 4.5:1 de
  /// contraste sobre el fondo `#121214`, así que el acorde usa su propio
  /// azul más claro ahí. En claro el acento sí contrasta bien, pero un
  /// poco más saturado se distingue mejor de los botones/acciones que ya
  /// usan `acento`.
  static const acordeClaro = Color(0xFF1F5BD6);
  static const acordeOscuro = Color(0xFF7FA8FF);

  /// Fondo de la ficha de acorde (sección de solo acordes) — una versión
  /// muy clara/oscura del color del acorde, no un gris neutro, para que la
  /// ficha se lea como "del mismo color que el acorde de adentro".
  static const fichaAcordeClaro = Color(0xFFEAF0FD);
  static const fichaAcordeOscuro = Color(0xFF1E2A44);

  static Color colorAcorde(Brightness brightness) =>
      brightness == Brightness.dark ? acordeOscuro : acordeClaro;

  static Color colorFichaAcorde(Brightness brightness) =>
      brightness == Brightness.dark ? fichaAcordeOscuro : fichaAcordeClaro;

  static ThemeData get dark => _base(Brightness.dark);
  static ThemeData get light => _base(Brightness.light);

  static ThemeData _base(Brightness brightness) {
    final esOscuro = brightness == Brightness.dark;
    final colorScheme = esOscuro
        ? const ColorScheme.dark(
            primary: acento,
            onPrimary: Colors.white,
            secondary: Color(0xFF8B8B94),
            onSecondary: Colors.white,
            error: error,
            onError: Colors.white,
            surface: Color(0xFF121214),
            onSurface: Color(0xFFE4E4E7),
            onSurfaceVariant: Color(0xFFA1A1AA),
            surfaceContainerLow: Color(0xFF18181B),
            surfaceContainer: Color(0xFF1C1C1F),
            surfaceContainerHigh: Color(0xFF232327),
            surfaceContainerHighest: Color(0xFF29292E),
            outline: Color(0xFF525258),
          )
        : const ColorScheme.light(
            primary: acento,
            onPrimary: Colors.white,
            secondary: Color(0xFF6B6B73),
            onSecondary: Colors.white,
            error: error,
            onError: Colors.white,
            surface: Color(0xFFFAFAFA),
            onSurface: Color(0xFF1C1C1F),
            onSurfaceVariant: Color(0xFF5C5C63),
            surfaceContainerLow: Color(0xFFF6F6F7),
            surfaceContainer: Color(0xFFF1F1F2),
            surfaceContainerHigh: Color(0xFFEAEAEC),
            surfaceContainerHighest: Color(0xFFE4E4E7),
            outline: Color(0xFFC7C7CD),
          );

    final textTheme = GoogleFonts.interTextTheme(
      esOscuro ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    );

    final avisos = ColoresAviso(esOscuro);
    final bordeError = OutlineInputBorder(
        borderRadius: BorderRadius.circular(radio),
        borderSide: const BorderSide(color: peligro, width: 2));
    return ThemeData(
      dialogTheme: DialogThemeData(
          backgroundColor: esOscuro ? colorScheme.surfaceContainer : colorScheme.surface,
          elevation: 5,
          shadowColor: Colors.black26,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
      snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          insetPadding: const EdgeInsets.all(16),
          backgroundColor: avisos.toastFondo,
          contentTextStyle: const TextStyle(fontSize: 14, color: toastTexto),
          actionTextColor: toastAccion,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      // Material 3 deja los títulos en peso regular por defecto — liviano
      // para una app que se lee de lejos (atril) y donde el título de
      // pantalla tiene que notarse de un vistazo. Antes cada pantalla
      // compensaba esto a mano con `?.copyWith(fontWeight: FontWeight.w600)`
      // repetido por todos lados (Login, Perfil, Detalle de alabanza...) —
      // ahora es el default, y una pantalla nueva no necesita acordarse de
      // repetirlo. `letterSpacing` un poco más cerrado en los títulos
      // grandes: Inter a esos tamaños se ve suelto con el tracking por
      // defecto de Material.
      textTheme: textTheme.copyWith(
        displaySmall: textTheme.displaySmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        headlineSmall: textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: textTheme.bodyLarge?.copyWith(fontSize: 18),
        bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 16),
        labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      // El título de la AppBar es el "dónde estoy parado" de cada
      // pantalla (Perfil, Mi equipo, Editar perfil...) — antes salía en
      // el gris/negro neutro de `onSurface` igual que cualquier otro
      // texto, chico y sin peso, así que no se distinguía de un lugar
      // más. Acá pasa al acento + Poppins bien negrita y más grande que
      // el `titleLarge` por defecto — mismo tratamiento que
      // `EncabezadoSeccion` — para que se note de entrada apenas se
      // entra a una pantalla nueva. Los íconos (flecha de volver,
      // acciones) pasan al mismo acento: antes quedaban en el gris/negro
      // neutro de siempre, que ya no hacía juego con el título azul de
      // al lado.
      appBarTheme: AppBarTheme(
        titleTextStyle: GoogleFonts.poppins(
          textStyle: textTheme.titleLarge,
          color: acento,
          fontWeight: FontWeight.w800,
          fontSize: 23,
        ),
        iconTheme: const IconThemeData(color: acento),
        actionsIconTheme: const IconThemeData(color: acento),
      ),
      inputDecorationTheme: InputDecorationTheme(
        errorBorder: bordeError, focusedErrorBorder: bordeError,
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(
          alpha: esOscuro ? 0.4 : 0.7,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radio),
          borderSide: BorderSide.none,
        ),
        // Más padding arriba que abajo: el label flotante (cuando el
        // campo tiene foco o contenido) necesita ese aire para no quedar
        // pegado al techo de la caja — sin esto se ve amontonado contra
        // el título de sección de arriba en vez de flotar con margen
        // propio.
        contentPadding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
        // El hint ("Ej. Guitarra...") tiene que leerse claramente como un
        // ejemplo, no como si ya hubiera algo escrito — opacidad baja lo
        // distingue del texto real qué se escribe (contraste completo).
        hintStyle: TextStyle(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
        labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        floatingLabelStyle: TextStyle(color: colorScheme.primary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radio),
          ),
          minimumSize: const Size.fromHeight(56), // mínimo táctil
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radio),
          ),
          minimumSize: const Size.fromHeight(56),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radio),
          ),
          minimumSize: const Size.fromHeight(56),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radio + 4),
        ),
      ),
      // Sin esto, Material 3 usa `secondaryContainer` (el gris neutro de
      // `secondary`, arriba) para la pastilla de selección — se ve como
      // un bulto gris/negro en vez de leerse como parte del acento de la
      // app. Acá la pestaña activa, su ícono y su etiqueta pasan al
      // acento; las inactivas quedan en una versión atenuada del mismo
      // azul en vez del gris neutro por defecto, para que toda la barra
      // se lea como "azul" y no "gris con un detalle azul".
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: acento.withValues(alpha: 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final seleccionado = states.contains(WidgetState.selected);
          return IconThemeData(
            color: seleccionado ? acento : acento.withValues(alpha: 0.6),
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final seleccionado = states.contains(WidgetState.selected);
          return GoogleFonts.inter(
            fontSize: 12,
            fontWeight: seleccionado ? FontWeight.w700 : FontWeight.w500,
            color: seleccionado ? acento : acento.withValues(alpha: 0.6),
          );
        }),
      ),
    );
  }
}

/// Paleta de avisos según el brillo del tema activo.
class ColoresAviso {
  const ColoresAviso(this.oscuro);
  final bool oscuro;
  static ColoresAviso of(BuildContext context) =>
      ColoresAviso(Theme.of(context).brightness == Brightness.dark);
  Color get peligroSuave => Color(oscuro ? 0xff3a1a21 : 0xfffdecef);
  Color get peligroTexto => oscuro ? const Color(0xffff8fa3) : AppTheme.peligro;
  Color get exito => Color(oscuro ? 0xff7bd88f : 0xff2e7d32);
  Color get exitoSuave => Color(oscuro ? 0xff16281b : 0xffe8f5e9);
  Color get infoSuave => Color(oscuro ? 0xff1e2a44 : 0xffeaf0fd);
  Color get infoTexto => Color(oscuro ? 0xff7fa8ff : 0xff1f5bd6);
  Color get toastFondo => Color(oscuro ? 0xff2e2e33 : 0xff1c1c1f);
}
