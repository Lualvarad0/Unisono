import 'package:app_alabanzas/widgets/toast_unisono.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/core/firestore/repositorio.dart';
import 'package:app_alabanzas/core/theme/app_theme.dart';
import 'package:app_alabanzas/models/equipo.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:app_alabanzas/services/foto_perfil_service.dart';
import 'package:app_alabanzas/services/preferencias_service.dart';
import 'package:app_alabanzas/screens/equipo/equipo_screen.dart';
import 'package:app_alabanzas/screens/notas/mis_notas_screen.dart';
import 'package:app_alabanzas/screens/perfil/acerca_de_screen.dart';
import 'package:app_alabanzas/screens/perfil/apariencia_screen.dart';
import 'package:app_alabanzas/screens/perfil/editar_perfil_screen.dart';
import 'package:app_alabanzas/widgets/encabezado_seccion.dart';
import 'package:app_alabanzas/widgets/visor_foto.dart';

/// Pestaña "Perfil": quién sos (nombre, correo, roles, datos personales,
/// foto) con edición completa en una pantalla propia — no un diálogo
/// flotante, ver `EditarPerfilScreen` — más los accesos a Mi equipo/Mis
/// notas/Apariencia/Acerca de y cerrar sesión, en formato lista de
/// configuración (como Ajustes de iOS/Android) en vez de una pila de
/// botones sueltos.
///
/// El correo es de Firebase Auth y no se edita acá — cambiarlo pide
/// reautenticación y no es parte de este pedido.
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final usuario = context.read<AutenticacionService>().usuarioActual;
    final uid = usuario?.uid;
    final temaBase = Theme.of(context);

    // Tipografía propia de esta pantalla nada más — Plus Jakarta Sans en
    // vez del Inter que usa el resto de la app. `GoogleFonts...TextTheme`
    // parte del `textTheme` ya definido en `AppTheme` (tamaños, pesos,
    // letterSpacing ya afinados ahí) y solo le cambia la tipografía, así
    // que Perfil no pierde ninguno de esos ajustes al cambiar de fuente.
    final tema = temaBase.copyWith(
      textTheme: GoogleFonts.plusJakartaSansTextTheme(temaBase.textTheme),
    );

    return Theme(
      data: tema,
      child: Scaffold(
        appBar: AppBar(title: const Text('Perfil')),
        body: StreamBuilder<List<Miembro>>(
          stream: context.read<Repositorio<Miembro>>().watchAll(),
          builder: (context, snapshot) {
            final equipo = snapshot.data ?? const <Miembro>[];
            final coincidencias = equipo.where((m) => m.uid == uid);
            final miembro = coincidencias.isEmpty ? null : coincidencias.first;
            return _Contenido(
              miembro: miembro,
              email: usuario?.email ?? '',
              equipo: equipo,
            );
          },
        ),
      ),
    );
  }
}

class _Contenido extends StatefulWidget {
  const _Contenido({
    required this.miembro,
    required this.email,
    required this.equipo,
  });

  final Miembro? miembro;
  final String email;

  /// Todo el equipo (con o sin roles) — hace falta para calcular si el
  /// instrumento propio se muestra con número (`Miembro.etiquetaInstrumento`).
  final List<Miembro> equipo;

  @override
  State<_Contenido> createState() => _ContenidoState();
}

class _ContenidoState extends State<_Contenido> {
  bool _subiendoFoto = false;

  Future<void> _cambiarFoto() async {
    final miembro = widget.miembro;
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    if (miembro == null || uid == null) return;
    setState(() => _subiendoFoto = true);
    try {
      // La ruta de Storage usa el UID de Firebase Auth (`uid`), no el id
      // del documento `Miembro` — la regla de seguridad compara contra
      // `request.auth.uid`, que es ese mismo UID, no el id de Firestore.
      final url = await context.read<FotoPerfilService>().elegirYSubir(uid);
      if (url == null || !mounted) return;
      await context
          .read<Repositorio<Miembro>>()
          .actualizar(miembro.id, miembro.copyWith(fotoUrl: url));
    } catch (_) {
      if (!mounted) return;
      mostrarToast(context, 'No pudimos subir la foto. Prueba de nuevo',
          tipo: TipoToast.error, textoAccion: 'Reintentar', onAccion: () {
        if (mounted) _cambiarFoto();
      });
    } finally {
      if (mounted) setState(() => _subiendoFoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final miembro = widget.miembro;
    final nombre = miembro?.nombreCompleto ?? '';
    final iniciales = nombre.trim().isEmpty ? '?' : nombre.trim()[0].toUpperCase();
    final preferencias = context.watch<PreferenciasService>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        // Encabezado tipo "tarjeta de cuenta" centrada — mismo patrón que
        // Google/Apple usan arriba de sus pantallas de cuenta. El avatar
        // lleva su propio distintivo de cámara encima (en vez de un botón
        // "Cambiar foto" aparte) porque es el gesto esperado en ese tipo
        // de pantalla y libera lugar para que el nombre/correo queden
        // centrados en vez de empujados por un botón al lado. La edición
        // de datos sigue viviendo en la lista de opciones ("Editar mi
        // perfil"), no acá arriba.
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
            child: Column(
              children: [
                _Avatar(
                  iniciales: iniciales,
                  fotoUrl: miembro?.fotoUrl,
                  subiendo: _subiendoFoto,
                  onCambiarFoto: miembro == null ? null : _cambiarFoto,
                ),
                const SizedBox(height: 16),
                Text(
                  nombre.isEmpty ? 'Sin nombre' : nombre,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.email,
                  textAlign: TextAlign.center,
                  style:
                      tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                if (miembro != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (miembro.roles.isEmpty)
                        const _Insignia(
                          icono: Icons.badge_outlined,
                          texto: 'Sin rol asignado',
                        )
                      else
                        for (final rol in miembro.roles)
                          _Insignia(icono: Icons.badge_outlined, texto: rol.nombreVisible),
                      _Insignia(
                        icono: Icons.music_note_outlined,
                        texto: miembro.etiquetaInstrumento(widget.equipo) ?? 'Sin instrumento',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text(
                        'Perfil completo',
                        style: tema.textTheme.bodySmall
                            ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                      ),
                      const Spacer(),
                      Text(
                        '${(miembro.progresoPerfil * 100).round()}%',
                        style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: miembro.progresoPerfil,
                      minHeight: 6,
                      backgroundColor: tema.colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (miembro != null &&
            (miembro.edad != null ||
                (miembro.telefono?.isNotEmpty ?? false) ||
                (miembro.instrumento?.isNotEmpty ?? false) ||
                miembro.nivelInstrumento != null)) ...[
          const SizedBox(height: 24),
          const EncabezadoSeccion('DATOS PERSONALES'),
          const SizedBox(height: 10),
          _listaOpciones([
            if (miembro.edad != null)
              ListTile(
                leading: const _IconoOpcion(Icons.cake_outlined),
                title: const Text('Edad'),
                trailing: Text('${miembro.edad} años'),
              ),
            if (miembro.telefono?.isNotEmpty ?? false)
              ListTile(
                leading: const _IconoOpcion(Icons.call_outlined),
                title: const Text('Teléfono'),
                trailing: Text(miembro.telefono!),
              ),
            if (miembro.instrumento?.isNotEmpty ?? false)
              ListTile(
                leading: const _IconoOpcion(Icons.music_note_outlined),
                title: const Text('Instrumento'),
                trailing: Text(miembro.instrumento!),
              ),
            if (miembro.nivelInstrumento != null)
              ListTile(
                leading: const _IconoOpcion(Icons.trending_up),
                title: const Text('Nivel'),
                trailing: Text(miembro.nivelInstrumento!.nombreVisible),
              ),
          ]),
        ],
        const SizedBox(height: 24),
        const EncabezadoSeccion('CUENTA'),
        const SizedBox(height: 10),
        // Cada opción en su propia tarjeta chica, no todas en una sola
        // Card separada por líneas divisorias — sin rayas cruzando toda
        // la fila, el agrupamiento visual lo da el espaciado parejo
        // entre tarjetas, igual que arriba. "Acerca de" queda al final a
        // propósito — es la última decisión que alguien busca en unos
        // Ajustes, justo antes de "Cerrar sesión" (fuera de esta lista,
        // por ser una acción distinta a las demás, no una navegación).
        _listaOpciones([
          if (miembro != null)
            ListTile(
              leading: const _IconoOpcion(Icons.manage_accounts_outlined),
              title: const Text('Editar mi perfil'),
              subtitle: const Text('Nombre, instrumento'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EditarPerfilScreen(miembro: miembro),
                ),
              ),
            ),
          ListTile(
            leading: const _IconoOpcion(Icons.groups_outlined),
            title: const Text('Mi equipo'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EquipoScreen()),
            ),
          ),
          ListTile(
            leading: const _IconoOpcion(Icons.sticky_note_2_outlined),
            title: const Text('Mis notas'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MisNotasScreen()),
            ),
          ),
          ListTile(
            leading: const _IconoOpcion(Icons.dark_mode_outlined),
            title: const Text('Apariencia'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  switch (preferencias.temaModo) {
                    ThemeMode.system => 'Sistema',
                    ThemeMode.light => 'Claro',
                    ThemeMode.dark => 'Oscuro',
                  },
                  style:
                      tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AparienciaScreen()),
            ),
          ),
          ListTile(
            leading: const _IconoOpcion(Icons.info_outline),
            title: const Text('Acerca de Unísono'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'v1',
                  style:
                      tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AcercaDeScreen()),
            ),
          ),
        ]),
        const SizedBox(height: 28),
        // Fuera de toda tarjeta a propósito: es una acción destructiva,
        // no una fila de navegación más — ponerla en una Card con la
        // misma forma que las filas de arriba la hacía leerse como "una
        // opción más" en vez de la única acción que termina la sesión.
        Center(
          child: TextButton.icon(
            onPressed: () => _mostrarCerrarSesion(context),
            icon: Icon(Icons.logout, color: tema.colorScheme.error),
            label: Text(
              'Cerrar sesión',
              style: TextStyle(color: tema.colorScheme.error, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

/// Hoja de confirmación antes de cerrar sesión de verdad — reemplaza la
/// acción directa de antes. El color rojo del botón principal y el
/// checkbox apagado por defecto son a propósito: cerrar sesión siempre
/// se puede deshacer entrando de nuevo, pero borrar lo descargado no.
Future<void> _mostrarCerrarSesion(BuildContext context) async {
  final equipo = context.read<Equipo>().nombre;
  final enLinea = context.read<ConectividadService>().watchEnLinea();
  final autenticacion = context.read<AutenticacionService>();
  final borrarDescargas = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _HojaCerrarSesion(equipo: equipo, enLinea: enLinea),
  );
  if (borrarDescargas == null) return;
  await autenticacion.cerrarSesion();
  if (borrarDescargas) {
    try {
      await FirebaseFirestore.instance.clearPersistence();
    } catch (_) {
      // Cerrar sesión ya ocurrió — lo importante. Si esto falla (por
      // ejemplo porque algún listener de Firestore no terminó de
      // cerrarse todavía), lo descargado simplemente queda donde estaba.
    }
  }
}

class _HojaCerrarSesion extends StatefulWidget {
  const _HojaCerrarSesion({required this.equipo, required this.enLinea});

  final String equipo;
  final Stream<bool> enLinea;

  @override
  State<_HojaCerrarSesion> createState() => _HojaCerrarSesionState();
}

class _HojaCerrarSesionState extends State<_HojaCerrarSesion> {
  bool _borrarDescargas = false;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final avisos = ColoresAviso.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: avisos.peligroSuave,
              child: const Icon(Icons.logout, color: AppTheme.peligro),
            ),
            const SizedBox(height: 16),
            Text(
              '¿Cerrar sesión?',
              style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Dejarás de recibir los cambios de ${widget.equipo} en este '
              'celular hasta que vuelvas a entrar.',
              style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
            ),
            StreamBuilder<bool>(
              stream: widget.enLinea,
              builder: (context, snapshot) {
                if (snapshot.data != false) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: avisos.ambarSuave,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.wifi_off, size: 18, color: avisos.ambarTexto),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'No tienes conexión. Lo que cambiaste sin internet '
                            'puede no haberse enviado todavía.',
                            style: TextStyle(fontSize: 13, color: avisos.ambarTexto),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _borrarDescargas,
              onChanged: (valor) => setState(() => _borrarDescargas = valor ?? false),
              title: const Text('Borrar también las alabanzas descargadas'),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC9344F)),
                onPressed: () => Navigator.of(context).pop(_borrarDescargas),
                child: const Text('Cerrar sesión'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cada fila en su propia Card chica, separadas por aire en vez de por
/// líneas divisorias — reemplaza al `ListTile.divideTiles` de antes
/// (una sola Card larga con rayas cruzando de punta a punta entre cada
/// fila), que se sentía recargado.
Widget _listaOpciones(List<Widget> filas) {
  return Column(
    children: [
      for (var i = 0; i < filas.length; i++) ...[
        if (i != 0) const SizedBox(height: 8),
        Card(margin: EdgeInsets.zero, child: filas[i]),
      ],
    ],
  );
}

/// Distintivo chico con ícono — rol e instrumento debajo del nombre, a
/// un vistazo, sin tener que abrir Editar mi perfil para ver qué
/// instrumento toca cada quién.
class _Insignia extends StatelessWidget {
  const _Insignia({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 15, color: tema.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            texto,
            style: tema.textTheme.labelLarge?.copyWith(color: tema.colorScheme.onSurface),
          ),
        ],
      ),
    );
  }
}

/// Ícono de cada fila de la lista de opciones, dentro de un círculo con
/// el acento bien tenue — mismo truco que usan Ajustes de iOS/Android
/// para que una lista larga de filas no se lea como texto plano
/// repetido: el ojo engancha primero con la forma/color del círculo.
class _IconoOpcion extends StatelessWidget {
  const _IconoOpcion(this.icono);

  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: tema.colorScheme.primary.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icono, size: 19, color: tema.colorScheme.primary),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.iniciales,
    required this.fotoUrl,
    required this.subiendo,
    this.onCambiarFoto,
  });

  final String iniciales;
  final String? fotoUrl;
  final bool subiendo;
  final VoidCallback? onCambiarFoto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final foto = fotoUrl;
    return GestureDetector(
      onTap: foto == null ? null : () => mostrarFotoCompleta(context, foto),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: 44,
            backgroundColor: AppTheme.acento.withValues(alpha: 0.16),
            backgroundImage: foto == null ? null : NetworkImage(foto),
            child: foto != null
                ? null
                : Text(
                    iniciales,
                    style: tema.textTheme.headlineMedium?.copyWith(
                      color: tema.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          if (subiendo)
            Positioned.fill(
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                child: const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              ),
            ),
          // Distintivo de cámara superpuesto en vez del botón "Cambiar
          // foto" aparte de antes — mismo gesto que WhatsApp/Instagram
          // usan en su pantalla de perfil, y deja el encabezado centrado
          // sin un botón al costado empujando el layout.
          if (onCambiarFoto != null && !subiendo)
            Positioned(
              right: -2,
              bottom: -2,
              child: GestureDetector(
                onTap: onCambiarFoto,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: tema.colorScheme.surfaceContainer, width: 2),
                  ),
                  child: const Icon(Icons.camera_alt, size: 15, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
