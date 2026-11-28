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
        final tema = Theme.of(context);
        return Material(
          color: tema.colorScheme.secondaryContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: [
                  Icon(Icons.system_update_outlined,
                      color: tema.colorScheme.onSecondaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Hay una versión nueva (${disponible.version})',
                          style: tema.textTheme.labelLarge?.copyWith(
                            color: tema.colorScheme.onSecondaryContainer,
                          ),
                        ),
                        if (disponible.notas != null &&
                            disponible.notas!.trim().isNotEmpty)
                          Text(
                            disponible.notas!,
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: tema.colorScheme.onSecondaryContainer,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        launchUrl(Uri.parse(_urlDescarga), mode: LaunchMode.externalApplication),
                    child: const Text('Descargar'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Cerrar',
                    onPressed: () => setState(() => _versionDescartada = disponible.version),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
