import 'package:app_alabanzas/widgets/banner_unisono.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app_alabanzas/services/actualizacion_service.dart';

/// Link fijo (no viene de `config/version`) a propósito: es siempre la
/// misma página de GitHub Releases, que a su vez siempre apunta al APK
/// más reciente — ver README, "Descargar la última versión Android".
const _urlDescarga = 'https://github.com/Lualvarad0/Unisono/releases/latest';

/// Aviso de "hay una versión nueva" arriba de `PrincipalShellScreen`. Se
/// puede cerrar (queda escondido hasta que haya una versión MÁS nueva
/// todavía, ver `_vistaId`) — no vuelve a aparecer cada vez que se abre
/// la app por la misma versión ya vista.
class BannerActualizacion extends StatefulWidget {
  const BannerActualizacion({super.key});

  @override
  State<BannerActualizacion> createState() => _BannerActualizacionState();
}

class _BannerActualizacionState extends State<BannerActualizacion> {
  String? _versionDescartada;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<VersionDisponible?>(
        stream: context.read<ActualizacionService>().watchVersionDisponible(),
        builder: (context, snapshot) {
          final disponible = snapshot.data;
          if (disponible == null || disponible.version == _versionDescartada) {
            return const SizedBox.shrink();
          }
          return SafeArea(
              bottom: false,
              child: BannerUnisono(
                  icono: Icons.system_update_outlined,
                  titulo: 'Hay una versión nueva (${disponible.version})',
                  mensaje: disponible.notas?.trim() ?? '',
                  acciones: [
                    OutlinedButton(
                        onPressed: () => setState(() => _versionDescartada = disponible.version),
                        child: const Text('Después')),
                    FilledButton(
                        onPressed: () => launchUrl(Uri.parse(_urlDescarga),
                            mode: LaunchMode.externalApplication),
                        child: const Text('Descargar'))
                  ]));
        });
  }
}
