import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../services/autenticacion_service.dart';
import '../../widgets/toast_unisono.dart';
import 'componentes_perfil.dart';

const proyecto = 'https://github.com/Lualvarad0/Unisono';
const descarga = 'https://app-alabanzas.web.app';
String? proveedor(BuildContext context) {
  final datos =
      context.read<AutenticacionService>().usuarioActual?.providerData;
  if (datos == null) return null;
  if (datos.any((p) => p.providerId == 'password')) return 'Correo';
  if (datos.any((p) => p.providerId == 'google.com')) return 'Google';
  return null;
}

Future<String?> versionInstalada() async {
  try {
    final v = (await PackageInfo.fromPlatform()).version;
    return v.isEmpty ? null : v;
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

Future<void> abrirEnlace(BuildContext context, Uri enlace) async {
  try {
    if (await launchUrl(enlace, mode: LaunchMode.externalApplication)) return;
  } on PlatformException catch (_) {
    /* Mostrar aviso también si Android rechaza el enlace. */
  }
  if (context.mounted) {
    mostrarToast(context, 'No se pudo abrir el enlace', tipo: TipoToast.error);
  }
}

Future<void> compartir(BuildContext context) async {
  final accion = await hojaPerfil<String>(
      context,
      Builder(
          builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Compartir Unísono',
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SelectableText(descarga),
                ListTile(
                    leading: const Icon(Icons.copy),
                    title: const Text('Copiar enlace'),
                    onTap: () => Navigator.pop(ctx, 'copiar')),
                ListTile(
                    leading: const Icon(Icons.chat_outlined),
                    title: const Text('Compartir por WhatsApp'),
                    onTap: () => Navigator.pop(ctx, 'enviar'))
              ])));
  if (!context.mounted || accion == null) return;
  if (accion == 'copiar') {
    await Clipboard.setData(const ClipboardData(text: descarga));
    if (context.mounted) mostrarToast(context, 'Enlace copiado');
  } else {
    await abrirEnlace(
        context,
        Uri.https('wa.me', '/',
            {'text': 'Descarga Unísono para tu grupo de alabanza: $descarga'}));
  }
}
