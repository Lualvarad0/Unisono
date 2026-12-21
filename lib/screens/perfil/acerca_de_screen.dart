import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/actualizacion_service.dart';
import '../../services/conectividad_service.dart';
import 'componentes_perfil.dart';
import 'enlaces_perfil.dart';

class AcercaDeScreen extends StatefulWidget {
  const AcercaDeScreen({super.key});
  @override
  State<AcercaDeScreen> createState() => _AcercaDeScreenState();
}

class _AcercaDeScreenState extends State<AcercaDeScreen> {
  late final instalada = versionInstalada();
  late final novedades =
      context.read<ActualizacionService?>()?.watchVersionDisponible();
  late final conexion = context.read<ConectividadService?>()?.watchEnLinea();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return FutureBuilder<String?>(
        future: instalada,
        builder: (context, snap) {
          final v = snap.data;
          void issue(String asunto) {
            final uri = Uri.parse('$proyecto/issues/new').replace(
                queryParameters: {
                  'title': '[$asunto] ',
                  if (v != null) 'body': 'Versión de Unísono: $v\n\n'
                });
            abrirEnlace(context, uri);
          }

          return StreamBuilder<VersionDisponible?>(
              stream: novedades,
              builder: (context, estado) {
                final nueva = estado.data;
                final version = nueva?.version ?? v;
                return PaginaPerfil('Acerca de Unísono', [
                  Column(spacing: 8, children: [
                    Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                            color: c.primary,
                            borderRadius: BorderRadius.circular(22)),
                        child: Icon(Icons.music_note_rounded,
                            color: c.onPrimary, size: 40)),
                    const Text('Unísono',
                        style: TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
                    if (v != null)
                      StreamBuilder<bool>(
                          stream: conexion,
                          builder: (_, red) {
                            final verificado = red.data == true &&
                                estado.connectionState ==
                                    ConnectionState.active &&
                                !estado.hasError;
                            return Text(
                                'Versión $v${nueva != null ? " · Actualización disponible" : verificado ? " · Al día" : ""}',
                                style: TextStyle(color: c.onSurfaceVariant));
                          }),
                    const Text(
                        'Para que todo el grupo de alabanza toque y cante al unísono, aunque no haya internet.',
                        textAlign: TextAlign.center)
                  ]),
                  if (version != null)
                    GrupoPerfil('NOVEDADES', [
                      FilaPerfil(Icons.auto_awesome_outlined,
                          'Qué hay de nuevo en $version', () {
                        if (nueva?.notas?.trim().isNotEmpty == true) {
                          hojaPerfil<void>(context, Text(nueva!.notas!));
                        } else {
                          abrirEnlace(context,
                              Uri.parse('$proyecto/releases/tag/v$version'));
                        }
                      }, acento: Acento.azul)
                    ]),
                  GrupoPerfil('AYUDA', [
                    FilaPerfil(Icons.bug_report_outlined,
                        'Reportar un problema', () => issue('Problema'),
                        acento: Acento.naranja),
                    FilaPerfil(Icons.lightbulb_outline, 'Sugerir una idea',
                        () => issue('Idea'),
                        acento: Acento.violeta)
                  ]),
                  GrupoPerfil('PROYECTO', [
                    FilaPerfil(Icons.code, 'Código abierto en GitHub',
                        () => abrirEnlace(context, Uri.parse(proyecto)),
                        valor: 'Lualvarad0'),
                    FilaPerfil(
                        Icons.share_outlined,
                        'Compartir Unísono con otro grupo',
                        () => compartir(context),
                        acento: Acento.rojo),
                    FilaPerfil(
                        Icons.description_outlined,
                        'Licencias',
                        () => showLicensePage(
                            context: context,
                            applicationName: 'Unísono',
                            applicationVersion: v))
                  ]),
                  Text(
                      'Hecho con ♡ para el grupo de alabanza de la Iglesia Cuadrangular Emmanuel.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: c.onSurfaceVariant))
                ]);
              });
        });
  }
}
