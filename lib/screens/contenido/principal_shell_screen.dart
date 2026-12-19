import 'package:app_alabanzas/services/conectividad_service.dart';
import 'package:app_alabanzas/widgets/banner_unisono.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_alabanzas/screens/contenido/home_screen.dart';
import 'package:app_alabanzas/screens/contenido/repertorio_screen.dart';
import 'package:app_alabanzas/screens/actividades/setlists_screen.dart';
import 'package:app_alabanzas/screens/en_vivo/en_vivo_screen.dart';
import 'package:app_alabanzas/screens/perfil/perfil_screen.dart';
import 'package:app_alabanzas/models/miembro.dart';
import 'package:app_alabanzas/repositories/miembro_repository.dart';
import 'package:app_alabanzas/services/autenticacion_service.dart';
import 'package:app_alabanzas/services/notificaciones_service.dart';
import 'package:app_alabanzas/services/sync_local/conexion_local_service.dart';
import 'package:app_alabanzas/services/sync_local/permisos_sync_local.dart';
import 'package:app_alabanzas/widgets/banner_actualizacion.dart';

/// Contenedor con la barra inferior de navegación (Inicio, Repertorio, En
/// vivo, Setlists, Perfil) — lo primero que se ve después de Acceso.
///
/// En vivo combina Firestore con la conexión local disponible.
class PrincipalShellScreen extends StatefulWidget {
  const PrincipalShellScreen({super.key});

  @override
  State<PrincipalShellScreen> createState() => _PrincipalShellScreenState();
}

class _PrincipalShellScreenState extends State<PrincipalShellScreen> {
  int _indice = 0;
  late final ConexionLocalService _conexion;
  late final _enLinea = context.read<ConectividadService>().watchEnLinea();

  @override
  void initState() {
    super.initState();
    _conexion = context.read<ConexionLocalService>();
    // Acá y no antes (ej. en Splash) porque recién acá hay garantía de
    // que ya se resolvió quién es el Miembro logueado — el token de
    // este dispositivo necesita saber a cuál guardárselo.
    final uid = context.read<AutenticacionService>().usuarioActual?.uid;
    if (uid != null) {
      context.read<NotificacionesService>().inicializar(uid);
      _iniciarSyncLocal(uid);
    }
  }

  @override
  void dispose() {
    _conexion.detener().catchError((Object error) {
      debugPrint('No se pudo cerrar Nearby: $error');
    });
    super.dispose();
  }

  /// Arranca la sincronización P2P de "Modo en vivo" (ver
  /// `ConexionLocalService`) apenas se sabe quién inició sesión: hace
  /// falta el `Miembro` para decidir si este celular anuncia (líder) o
  /// busca (el resto). Sin los permisos de Bluetooth/ubicación no tiene
  /// sentido ni intentarlo — Nearby Connections falla en silencio sin
  /// ellos.
  Future<void> _iniciarSyncLocal(String uid) async {
    final miembro = await context.read<MiembroRepository>().buscarPorUid(uid);
    if (!mounted) return;
    final permisosOk = await pedirPermisosSyncLocal().catchError((Object _) => false);
    if (!permisosOk || !mounted) return;
    await _conexion.iniciar(
      nombreDispositivo: miembro?.nombre ?? 'Integrante',
      esLider: miembro?.roles.contains(RolMiembro.lider) ?? false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // No es `static const` porque Home necesita un callback que capture
    // `this` (para cambiar de pestaña a "En vivo" al tocar "Modo en
    // vivo") — el resto de las pantallas sigue siendo `const`.
    final pantallas = [
      HomeScreen(
          onRepertorio: () => setState(() => _indice = 1),
          onModoEnVivo: () => setState(() => _indice = 2)),
      const RepertorioScreenSinAppBar(),
      const EnVivoScreen(),
      const SetlistsScreen(),
      const PerfilScreen(),
    ];
    return Scaffold(
      body: Column(
        children: [
          const BannerActualizacion(),
          if (_indice != 0)
            StreamBuilder<bool>(
                stream: _enLinea,
                builder: (context, estado) => estado.data == false
                    ? const SafeArea(
                        bottom: false,
                        child: BannerUnisono(
                            tono: TonoBanner.neutro,
                            icono: Icons.cloud_off,
                            titulo: 'Sin conexión',
                            mensaje:
                                'Tu repertorio está disponible offline. Los cambios se guardan cuando vuelva internet.'))
                    : const SizedBox.shrink()),
          Expanded(child: SafeArea(child: pantallas[_indice])),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant))),
          child: NavigationBar(
            selectedIndex: _indice,
            onDestinationSelected: (i) => setState(() => _indice = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Inicio'),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                label: 'Repertorio',
              ),
              NavigationDestination(icon: Icon(Icons.sensors), label: 'En vivo'),
              NavigationDestination(
                icon: Icon(Icons.event_note_outlined),
                label: 'Setlists',
              ),
              NavigationDestination(icon: Icon(Icons.person_outline), label: 'Perfil'),
            ],
          )),
    );
  }
}

/// `RepertorioScreen` ya trae su propio `AppBar` (para cuando se navega a
/// ella desde un botón); acá, como pestaña del shell, no hace falta
/// duplicar la barra superior.
class RepertorioScreenSinAppBar extends StatelessWidget {
  const RepertorioScreenSinAppBar({super.key});

  @override
  Widget build(BuildContext context) => const RepertorioScreen();
}
